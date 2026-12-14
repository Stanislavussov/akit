import AKitFoundation
import AKitSkills
import Foundation
import Yams

/// Copies skills (global `~/.agents/skills` by default, or a project's skills folder) into
/// the brain library and lists them in a layer, `core` by default. The originals stay where
/// they are: harnesses keep reading them until the layer is rendered.
public enum BrainImport {
    public struct Candidate: Identifiable, Hashable, Sendable {
        public enum State: Hashable, Sendable {
            /// Not in the brain yet: copied.
            case new
            /// The brain has the same files: only listed in the layer.
            case same
            /// The brain has a different skill with this name: left alone.
            case different
        }

        public var id: String { name }
        public let name: String
        /// The skill folder being imported (symlinks resolved).
        public let folder: URL
        public let state: State
        /// Where it was installed from (`npx skills` or AKit lock), e.g. `mattpocock/skills`.
        public let source: String?
        /// Already listed in the layer.
        public let inLayer: Bool
        /// Files that are not copied, with the reason, e.g. `.env (may hold secrets)`.
        public let skipped: [String]

        /// Nothing to copy and nothing to list.
        public var isDone: Bool { state == .same && inLayer }

        /// What an import does with it, as the Import sheet and `akit import skills` say it.
        public func status(layer: String) -> String {
            switch state {
            case .new: inLayer ? "copy (already in \(layer))" : "copy"
            case .same: inLayer ? "already imported" : "same copy in the brain; add to \(layer)"
            case .different: "a different copy is in the brain; skipped"
            }
        }
    }

    public struct Plan: Sendable {
        public let source: URL
        /// The brain the plan was made for; apply writes only there.
        public let brainRoot: URL
        public let candidates: [Candidate]
        /// The layer the skills are listed in.
        public let layer: String
        /// How they are listed: manual for core, which every project sees.
        public let mode: LayerSkill.Mode
        /// Current `layers/<layer>/layer.yaml`, empty when the file doesn't exist.
        public let layerBefore: String
    }

    public struct Failure: Error, LocalizedError {
        public let message: String
        public var errorDescription: String? { message }
    }

    public static func defaultSource(home: URL) -> URL {
        home.appending(path: ".agents/skills", directoryHint: .isDirectory)
    }

    static func layerFile(_ layer: String, in root: URL) -> URL { root.appending(path: "layers/\(layer)/layer.yaml") }

    /// What an import from `source` into `layer` would do. Only reads.
    public static func plan(from source: URL, into brainRoot: URL, layer: String = "core", mode: LayerSkill.Mode = .manual,
                            env: HarnessEnvironment) -> Plan {
        let fm = FileManager.default
        let lock = SkillLock.read(in: env)
        let before = (try? String(contentsOf: layerFile(layer, in: brainRoot), encoding: .utf8)) ?? ""
        // From the file itself, not the last scan: it may have been edited since.
        let inLayer = Set((try? LayerManifest.parse(before, folder: URL(filePath: "/\(layer)")))?.layer.skills.map(\.name) ?? [])
        let items = (try? fm.contentsOfDirectory(at: source, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []

        let candidates = items.compactMap { item -> Candidate? in
            // claude.ai skills live in `synced/` and are managed by Claude.
            guard item.lastPathComponent != "synced" else { return nil }
            return candidate(item.lastPathComponent, folder: item.resolvingSymlinksInPath(), brainRoot: brainRoot, lock: lock,
                             inLayer: inLayer)
        }
        .sorted { $0.name < $1.name }
        return Plan(source: source, brainRoot: brainRoot, candidates: candidates, layer: layer, mode: mode, layerBefore: before)
    }

    /// An import of one skill folder under `name`, into the library only (no layer is read or
    /// changed with `apply(listInLayer: false)`). Only that folder is read, never its parent: a
    /// skill linked from a development folder doesn't drag the folder's other items in.
    public static func plan(skill folder: URL, name: String, into brainRoot: URL, env: HarnessEnvironment) -> Plan {
        let real = folder.resolvingSymlinksInPath()
        let found = candidate(name, folder: real, brainRoot: brainRoot, lock: SkillLock.read(in: env), inLayer: [], lockFolder: folder)
        return Plan(source: folder.deletingLastPathComponent(), brainRoot: brainRoot, candidates: found.map { [$0] } ?? [], layer: "core",
                    mode: .manual, layerBefore: (try? String(contentsOf: layerFile("core", in: brainRoot), encoding: .utf8)) ?? "")
    }

    /// A skill folder as an import candidate; nil when the name is not a skill name or it has no SKILL.md.
    static func candidate(_ name: String, folder: URL, brainRoot: URL, lock: SkillLock, inLayer: Set<String>,
                          lockFolder: URL? = nil) -> Candidate? {
        let fm = FileManager.default
        guard Condition.isIdentifier(name), fm.fileExists(atPath: folder.appending(path: "SKILL.md").path) else { return nil }
        let contents = copyable(folder)
        let existing = brainRoot.appending(path: "skills/\(name)")
        let state: Candidate.State = !fm.fileExists(atPath: existing.path) ? .new
            : sameFiles(contents.files, copyable(existing).files) ? .same : .different
        let source = lock.source(forSkillFolder: folder) ?? lockFolder.flatMap { lock.source(forSkillFolder: $0) }
        return Candidate(name: name, folder: folder, state: state, source: source, inLayer: inLayer.contains(name), skipped: contents.skipped)
    }

    /// Where a skill came from, fit for a commit message: `owner/repo`, or a URL's host and path,
    /// without credentials, query, fragment or line breaks; nil when nothing is left.
    static func sourceNote(_ origin: String) -> String? {
        var text = origin.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        for prefix in ["skills.sh · ", "Your copy of "] where text.hasPrefix(prefix) { text.removeFirst(prefix.count) }
        if text.hasSuffix(" (renamed)") { text.removeLast(" (renamed)".count) }
        text = text.trimmingCharacters(in: .whitespaces)
        // A local path never goes into a commit.
        if text.lowercased().hasPrefix("file:") || text.hasPrefix("/") || text.hasPrefix("~") { return nil }
        if let end = text.firstIndex(where: { "?#".contains($0) }) { text = String(text[..<end]) }
        if let scheme = text.range(of: "://") {
            text = String(text[scheme.upperBound...])
            // Credentials end at the last `@` (a password may hold a `/`).
            if let at = text.lastIndex(of: "@") { text = String(text[text.index(after: at)...]) }
        } else {
            // `token@host/o/r`, `user:pass@host/o/r`, `git@host:o/r`: up to the last `@` before the first `/`.
            let firstSlash = text.firstIndex(of: "/") ?? text.endIndex
            if let at = text[..<firstSlash].lastIndex(of: "@") { text = String(text[text.index(after: at)...]) }
            // `host:o/r` (scp-like) → `host/o/r`.
            let slash = text.firstIndex(of: "/") ?? text.endIndex
            if let colon = text[..<slash].firstIndex(of: ":") { text.replaceSubrange(colon...colon, with: "/") }
        }
        if text.hasSuffix(".git") { text.removeLast(4) }
        let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-/:")
        text = String(text.filter { allowed.contains($0) }.prefix(200)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return text.isEmpty ? nil : text
    }

    /// The layer after listing these skills in the plan's mode.
    public static func layerAfter(_ plan: Plan, importing names: [String]) throws(Failure) -> String {
        let add = plan.candidates.filter { names.contains($0.name) && $0.state != .different && !$0.inLayer }.map(\.name)
        return try addSkills(add, mode: plan.mode, to: plan.layerBefore, layer: plan.layer)
    }

    /// Copies the chosen skills, updates the layer and commits both, if the brain is a git repo.
    /// Returns the names that were copied. `listInLayer` false only copies them into the library,
    /// with no layer edit (Move to Project lists the skill in a project's answers instead).
    /// The commit message names where each new skill was installed from (`owner/repo`), so the
    /// brain's copy keeps its origin.
    @discardableResult
    public static func apply(_ plan: Plan, importing names: [String], listInLayer: Bool = true,
                             env: HarnessEnvironment) async throws(Failure) -> [String] {
        let root = plan.brainRoot
        if let problem = await BrainGit.commitProblem(brain: root, env: env) { throw Failure(message: problem) }
        let chosen = plan.candidates.filter { names.contains($0.name) && $0.state != .different }
        let after = listInLayer ? try layerAfter(plan, importing: names) : plan.layerBefore
        let layerChanges = after != plan.layerBefore
        let file = layerFile(plan.layer, in: root), filePath = "layers/\(plan.layer)/layer.yaml"
        let fm = FileManager.default
        let isRepo = fm.fileExists(atPath: root.appending(path: ".git").path)

        // The layer may have changed since the plan was made.
        let current = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        guard !listInLayer || current == plan.layerBefore else {
            throw Failure(message: "\(filePath) changed since the preview. Open the import again.")
        }
        let toCopy = chosen.filter { $0.state == .new }
        let paths = toCopy.map { "skills/\($0.name)" } + (layerChanges ? [filePath] : [])
        // The import commit must hold only the import, not earlier edits to these paths.
        if isRepo, !paths.isEmpty {
            let status = try await git(["status", "--porcelain", "--"] + paths, in: root, env: env)
            if !status.isEmpty {
                throw Failure(message: "The brain has uncommitted changes in \(status.split(separator: "\n").map { $0.dropFirst(3) }.joined(separator: ", ")). Commit or discard them first.")
            }
        }
        for candidate in toCopy where fm.fileExists(atPath: root.appending(path: "skills/\(candidate.name)").path) {
            throw Failure(message: "skills/\(candidate.name) appeared in the brain after the preview. Open the import again.")
        }

        var copied: [String] = []
        do {
            for candidate in toCopy {
                let target = root.appending(path: "skills/\(candidate.name)")
                do {
                    try copy(candidate.folder, to: target)
                } catch {
                    try? fm.removeItem(at: target)  // only the folder this call created
                    throw error
                }
                copied.append(candidate.name)
            }
            if layerChanges {
                try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data(after.utf8).write(to: file, options: .atomic)
            }
        } catch {
            throw Failure(message: "The import stopped: \(error.localizedDescription) Copied: \(copied.isEmpty ? "nothing" : copied.joined(separator: ", ")); the \(plan.layer) layer was not changed.")
        }

        guard isRepo, !paths.isEmpty else { return copied }
        let message = listInLayer ? "Import \(chosen.count) skill\(chosen.count == 1 ? "" : "s") into the \(plan.layer) layer"
            : toCopy.count == 1 ? "Import skill \(toCopy[0].name)" : "Import \(toCopy.count) skills"
        let sources = toCopy.compactMap { candidate in candidate.source.flatMap(sourceNote).map { "Source of \(candidate.name): \($0)" } }
        _ = try await git(["add", "--"] + paths, in: root, env: env)
        let style: BrainGit.CommitStyle
        do {
            style = try await BrainGit.commitStyle(brain: root, env: env)
        } catch {
            throw Failure(message: "Copied, but not committed: \(error.message)")
        }
        // Only these paths: whatever else is staged in the brain stays staged.
        var commit: [String] = style.options + ["commit", "--quiet"]
        commit += style.commitFlags + ["-m", message]
        if !sources.isEmpty { commit += ["-m", sources.joined(separator: "\n")] }
        commit += ["--"] + paths
        _ = try await git(commit, in: root, env: env, environment: style.environment)
        return copied
    }

    private static func git(_ arguments: [String], in root: URL, env: HarnessEnvironment,
                            environment given: [String: String]? = nil) async throws(Failure) -> String {
        guard let git = env.findExecutable("git") else {
            throw Failure(message: "git was not found, so the brain can't be checked or committed.")
        }
        var environment = env.variables
        environment["PATH"] = env.pathForChildProcesses
        let result = await ProcessRunner.run(git, arguments: arguments, directory: root, environment: given ?? environment, timeout: 30)
        guard let result, result.succeeded else {
            let output = result?.output.trimmingCharacters(in: .whitespacesAndNewlines) ?? "git couldn't be started."
            // The command's name, past any `-c` options.
            var name = "git"
            for (index, word) in arguments.enumerated() where !word.hasPrefix("-") && (index == 0 || arguments[index - 1] != "-c") {
                name = word
                break
            }
            throw Failure(message: "git \(name) failed: \(output)")
        }
        return result.output.trimmingCharacters(in: .newlines)
    }

    // MARK: - What gets copied

    /// Regular files of a skill folder that go into the brain, by relative path, and what is
    /// left out: git data, files that usually hold secrets, and links pointing outside the skill.
    /// Links inside the skill are copied as the files they point to.
    static func copyable(_ folder: URL) -> (files: [String: URL], skipped: [String]) {
        let fm = FileManager.default
        let base = folder.resolvingSymlinksInPath().standardizedFileURL.path
        var files: [String: URL] = [:], skipped: [String] = []
        guard let walker = fm.enumerator(at: URL(filePath: base), includingPropertiesForKeys: [.isSymbolicLinkKey, .isDirectoryKey]) else {
            return (files, skipped)
        }
        for case let url as URL in walker {
            let path = url.standardizedFileURL.path
            guard path.hasPrefix(base + "/") else { continue }
            let relative = String(path.dropFirst(base.count + 1))
            let name = url.lastPathComponent
            if name == ".DS_Store" { continue }
            if name == ".git" {
                walker.skipDescendants()
                skipped.append("\(relative) (git data)")
                continue
            }
            let values = try? url.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey])
            var real = url
            if values?.isSymbolicLink == true {
                real = url.resolvingSymlinksInPath()
                guard real.standardizedFileURL.path.hasPrefix(base + "/") else {
                    skipped.append("\(relative) (link outside the skill)")
                    continue
                }
            }
            var isFolder: ObjCBool = false
            guard fm.fileExists(atPath: real.path, isDirectory: &isFolder) else {
                skipped.append("\(relative) (broken link)")
                continue
            }
            if isFolder.boolValue {
                // A linked folder inside the skill: its files are listed at their real path.
                continue
            }
            if SecretFilter.isSecretFile(relative) || [".pem", ".key", ".p12"].contains(where: name.hasSuffix) {
                skipped.append("\(relative) (may hold secrets)")
                continue
            }
            files[relative] = real
        }
        return (files, skipped.sorted())
    }

    /// The files an import copies from a skill folder, by relative path (see `copyable`).
    public static func copyableFiles(in folder: URL) -> [String: URL] { copyable(folder).files }

    /// What an import leaves out of a skill folder, with the reason (`.git (git data)`).
    public static func skippedFiles(in folder: URL) -> [String] { copyable(folder).skipped }

    private static func copy(_ folder: URL, to target: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: target, withIntermediateDirectories: true)
        for (relative, source) in copyable(folder).files {
            let destination = target.appending(path: relative)
            try fm.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.copyItem(at: source, to: destination)
        }
    }

    /// Same relative file paths with the same bytes.
    static func sameFiles(_ left: [String: URL], _ right: [String: URL]) -> Bool {
        guard left.keys.sorted() == right.keys.sorted() else { return false }
        return left.allSatisfy { path, url in
            right[path].map { FileManager.default.contentsEqual(atPath: url.path, andPath: $0.path) } ?? false
        }
    }

    // MARK: - layer.yaml edit

    /// Adds `- name: x / mode: m` entries to the top-level `skills:` list, keeping the
    /// rest of the file (comments, order, line endings) as it is.
    static func addSkills(_ names: [String], mode: LayerSkill.Mode, to text: String, layer: String = "core") throws(Failure) -> String {
        do {
            return try LayerEditor.addingSkills(names, mode: mode, to: text)
        } catch {
            throw Failure(message: "layers/\(layer)/layer.yaml: \(error.message)")
        }
    }
}
