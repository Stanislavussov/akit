import AKitFoundation
import Foundation

/// The npm packages a change imports or upgrades, copied into the context pack
/// (`context/packages/`) at the lockfile's versions, so the passes read a package's `exports`,
/// types and code instead of guessing: a review worktree has no `node_modules`. They come from
/// bun's cache or from the checkout's `node_modules`, never from the network.
enum ReviewPackages {
    struct Package: Equatable {
        /// The name the code imports (an npm alias keeps its own name).
        var name: String
        /// The installed package and its version, at the base and at the head commit.
        var base: Locked?
        var head: Locked?
        var upgraded: Bool { base != nil && head != nil && base != head }
    }

    struct Locked: Equatable {
        var package: String
        var version: String
    }

    /// At most this many packages, each at most `packageBytes`, all at most `totalBytes`.
    static let maxPackages = 40
    static let packageBytes = 8 << 20
    static let totalBytes = 40 << 20
    static let fileBytes = 1 << 20
    static let textExtensions: Set<String> = ["js", "mjs", "cjs", "jsx", "ts", "mts", "cts", "tsx", "json", "md", "css", "txt", "yaml", "yml"]

    /// The package names that added or removed lines import (`from "x"`, `import("x")`,
    /// `require("x")`): `@scope/name` or `name`, never a relative path or a `node:` module.
    static func imported(in patch: String) -> [String] {
        let pattern = #"(?:\bfrom\s+|\bimport\s*\(\s*|\brequire\s*\(\s*|^\s*import\s+)["']([^"'./][^"']*)["']"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        var names: [String] = []
        for line in patch.split(separator: "\n") where (line.hasPrefix("+") || line.hasPrefix("-")) && !line.hasPrefix("+++") && !line.hasPrefix("---") {
            let text = String(line.dropFirst())
            for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                guard let range = Range(match.range(at: 1), in: text) else { continue }
                let specifier = String(text[range])
                guard !specifier.contains(":") else { continue }
                let parts = specifier.split(separator: "/")
                let name = specifier.hasPrefix("@") ? parts.prefix(2).joined(separator: "/") : String(parts.first ?? "")
                if !name.isEmpty, !names.contains(name) { names.append(name) }
            }
        }
        return names
    }

    /// The hoisted packages of a lockfile by the name the code imports: `bun.lock` (text) or
    /// `package-lock.json`. Workspace packages and links are left out.
    static func locked(_ text: String, file: String) -> [String: Locked] {
        var result: [String: Locked] = [:]
        if file == "bun.lock" {
            // `"name": ["package@version", …` at the top level of `packages`; nested installs are `parent/name`.
            let pattern = #"^\s*"((?:@[^"/]+/)?[^"/]+)":\s*\["((?:@[^"@/]+/)?[^"@]+)@([^"]+)""#
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]) else { return [:] }
            for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                guard let name = Range(match.range(at: 1), in: text).map({ String(text[$0]) }),
                      let package = Range(match.range(at: 2), in: text).map({ String(text[$0]) }),
                      let version = Range(match.range(at: 3), in: text).map({ String(text[$0]) }),
                      !version.contains(":"), result[name] == nil else { continue }
                result[name] = Locked(package: package, version: version)
            }
        } else if let object = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
                  let packages = object["packages"] as? [String: Any] {
            for (key, value) in packages {
                guard key.hasPrefix("node_modules/"), let entry = value as? [String: Any], let version = entry["version"] as? String,
                      entry["link"] as? Bool != true else { continue }
                let name = String(key.dropFirst("node_modules/".count))
                guard !name.contains("/node_modules/") else { continue }
                result[name] = Locked(package: entry["name"] as? String ?? name, version: version)
            }
        }
        return result
    }

    /// The lockfiles AKit reads, in order.
    static let lockfiles = ["bun.lock", "package-lock.json"]

    /// The packages to copy: the upgraded ones the code imports first, then the other upgraded ones,
    /// then the imported ones; each known to a lockfile at the base or the head.
    static func plan(imported: [String], base: [String: Locked], head: [String: Locked]) -> [Package] {
        let upgraded = Set(head.keys).union(base.keys).filter { base[$0] != nil && head[$0] != nil && base[$0] != head[$0] }
        let importedSet = Set(imported)
        let order = imported.filter { upgraded.contains($0) } + upgraded.subtracting(importedSet).sorted()
            + imported.filter { !upgraded.contains($0) }
        var result: [Package] = []
        for name in order where !result.contains(where: { $0.name == name }) && (base[name] != nil || head[name] != nil) {
            result.append(Package(name: name, base: base[name], head: head[name]))
        }
        return Array(result.prefix(maxPackages))
    }

    /// Where a package at a version is on this Mac: bun's cache (`<cache>/@scope/name@version@@…`),
    /// or the checkout's `node_modules` when its version matches.
    static func find(_ locked: Locked, bunCache: URL, checkout: URL?) -> URL? {
        let parts = locked.package.split(separator: "/").map(String.init)
        let folder = parts.count == 2 ? bunCache.appending(path: parts[0]) : bunCache
        let prefix = "\(parts.last ?? locked.package)@\(locked.version)@@"
        if let found = FileWalk.children(of: folder).filter({ $0.lastPathComponent.hasPrefix(prefix) })
            .sorted(by: { ($0.lastPathComponent.contains("patch_hash") ? 1 : 0, $0.lastPathComponent) < ($1.lastPathComponent.contains("patch_hash") ? 1 : 0, $1.lastPathComponent) })
            .first(where: { FileWalk.isRegularFile($0.appending(path: "package.json")) }) {
            return found
        }
        if let checkout {
            let installed = checkout.appending(path: "node_modules/\(locked.package)")
            if let data = try? Data(contentsOf: installed.appending(path: "package.json")),
               let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any], object["version"] as? String == locked.version {
                return installed
            }
        }
        return nil
    }

    /// Copies a package's text files (no nested `node_modules`, no source maps, no blocked names)
    /// into `target`, scrubbed; returns the bytes written.
    static func copy(_ package: URL, to target: URL, budget: Int, scrub: Scrubber.OwnPatterns) throws -> Int {
        var written = 0
        // Paths relative to the resolved folder: `/var` and `/private/var` are one folder.
        let root = package.resolvingSymlinksInPath()
        guard let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey]) else { return 0 }
        for case let url as URL in walker {
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey])
            let path = url.resolvingSymlinksInPath().path
            guard path.hasPrefix(root.path + "/") else { walker.skipDescendants(); continue }
            let relative = String(path.dropFirst(root.path.count + 1))
            if values?.isDirectory == true {
                if url.lastPathComponent == "node_modules" || url.lastPathComponent.hasPrefix(".") { walker.skipDescendants() }
                continue
            }
            let size = values?.fileSize ?? 0
            let ext = url.pathExtension.lowercased()
            guard textExtensions.contains(ext) || url.lastPathComponent.uppercased().hasPrefix("LICENSE"), size <= fileBytes,
                  !ReviewExtension.isBlocked(relative), written + size <= budget,
                  let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            let out = target.appending(path: relative)
            try FileManager.default.createDirectory(at: out.deletingLastPathComponent(), withIntermediateDirectories: true)
            let scrubbed = Scrubber.scrub(text, own: scrub).text
            try Data(scrubbed.utf8).write(to: out)
            written += scrubbed.utf8.count
        }
        return written
    }

    struct Result {
        /// `packages.md`, or nil when the change imports and upgrades no locked package.
        var text: String?
        /// Packages at a version this Mac doesn't have.
        var missing: [String] = []
    }

    /// Copies the packages into `<context>/packages/<name>@<version>/` and writes their list.
    static func gather(worktree: URL, base: String, patch: String, context: URL, checkout: URL?, scrub: Scrubber.OwnPatterns,
                       env: HarnessEnvironment) async -> Result {
        guard let lockfile = lockfiles.first(where: { FileWalk.isRegularFile(worktree.appending(path: $0)) }),
              let headText = try? String(contentsOf: worktree.appending(path: lockfile), encoding: .utf8) else { return Result() }
        var baseText = ""
        if ReviewGather.isCommitID(base), let git = env.findExecutable("git"),
           let shown = await ProcessRunner.run(git, arguments: ["-C", worktree.path, "show", "\(base):\(lockfile)"], environment: env.gitVariables,
                                               timeout: 60), shown.succeeded {
            baseText = shown.output
        }
        let headLocked = locked(headText, file: lockfile)
        let packages = plan(imported: imported(in: patch), base: baseText.isEmpty ? headLocked : locked(baseText, file: lockfile), head: headLocked)
        guard !packages.isEmpty else { return Result() }
        let bunCache = env.variables["BUN_INSTALL_CACHE_DIR"].map { URL(filePath: $0) }
            ?? env.homeDirectory.appending(path: ".bun/install/cache")
        var result = Result()
        var total = 0
        var rows: [String] = []
        for package in packages {
            var cells: [String] = []
            let versions = [package.base, package.head].compactMap { $0 }
            for (index, locked) in versions.enumerated() where !versions.prefix(index).contains(locked) {
                let folderName = "\(package.name)@\(locked.version)"
                guard let source = find(locked, bunCache: bunCache, checkout: checkout) else {
                    result.missing.append("\(locked.package)@\(locked.version)")
                    cells.append("\(locked.version) (not on this Mac)")
                    continue
                }
                let budget = min(packageBytes, totalBytes - total)
                let written = budget > 0 ? (try? copy(source, to: context.appending(path: "packages/\(folderName)"), budget: budget, scrub: scrub)) ?? 0 : 0
                total += written
                cells.append(written > 0 ? "\(locked.version): `context/packages/\(folderName)/`" : "\(locked.version) (over the size limit)")
            }
            let alias = package.head.map(\.package) ?? package.base.map(\.package) ?? package.name
            let label = "`\(package.name)`" + (alias == package.name ? "" : " (alias of `\(alias)`)")
            let change = package.upgraded ? "\(package.base!.version) → \(package.head!.version)" : (package.head ?? package.base).map(\.version) ?? ""
            rows.append("| \(label) | \(change) | \(cells.joined(separator: "; ")) |")
        }
        result.text = """
        # Packages the change imports or upgrades

        From `\(lockfile)` at the base and at the head commit, copied from this Mac's package caches (text files only, \
        no nested node_modules). Read a package's `package.json` (`exports`, `main`, `types`, `sideEffects`) and its type \
        declarations before you judge an import, an upgrade or a removed API; an upgraded one has both versions, so diff them.

        | Package | Version | Folder |
        |---|---|---|
        \(rows.joined(separator: "\n"))

        """
        return result
    }
}
