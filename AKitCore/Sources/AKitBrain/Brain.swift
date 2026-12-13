import AKitFoundation
import Foundation

/// The brain repo: your skill library, layers and project metadata.
/// No harness reads it; AKit renders from it. Read-only for now.
public struct Brain: Sendable {
    /// A skill in `brain/skills/<name>/SKILL.md`.
    public struct Skill: Identifiable, Hashable, Sendable {
        public var id: String { name }
        /// The folder name, used by layers to refer to it.
        public let name: String
        public let description: String
        public let folder: URL
        public var file: URL { folder.appending(path: "SKILL.md") }
    }

    /// Something wrong in the brain, shown next to what it belongs to.
    public struct Problem: Hashable, Sendable {
        /// The layer it belongs to; nil for the brain as a whole.
        public let layer: String?
        public let message: String
    }

    /// A project set up from the brain: `projects/<id>/answers.json` and its lock.
    /// The id comes from the git remote, so it is the same on every Mac.
    public struct Project: Identifiable, Hashable, Sendable {
        /// `github.com/owner/repo`, `local/<path>` or `home/<host>`.
        public let id: String
        public let answers: ProjectAnswers
        /// The brain commit the last Apply rendered from.
        public let brainCommit: String?

        /// A machine's home folder, which gets the core layer.
        public var isHome: Bool { id.hasPrefix("home/") }
        /// The repo or folder name; the host for a home folder.
        public var name: String { id.split(separator: "/").last.map(String.init) ?? id }

        public init(id: String, answers: ProjectAnswers, brainCommit: String?) {
            self.id = id
            self.answers = answers
            self.brainCommit = brainCommit
        }
    }

    public let root: URL
    public let skills: [Skill]
    public let layers: [Layer]
    /// `layers/review` belongs to AKit Review.
    public static let reviewLayer = "review"
    public let problems: [Problem]
    public var projects: [Project] = []

    /// Default location; overridable in Settings and `akit config`.
    public static let defaultPath = "~/.akit/registry"

    public static func defaultRoot(home: URL) -> URL {
        home.appending(path: ".akit/registry", directoryHint: .isDirectory)
    }

    /// The brain the app and the command use: `brain` in `~/.akit/config.json`, else the default.
    /// A `--brain` option comes before it.
    public static func root(env: HarnessEnvironment) throws -> URL {
        try AKitConfig.load(env: env).brain.map(env.expand) ?? defaultRoot(home: env.homeDirectory)
    }

    /// Fields every layer can use without declaring them.
    public static let builtInFields: Set = ["project_name", "target"]

    public func problems(of layer: String) -> [Problem] { problems.filter { $0.layer == layer } }

    /// This brain with the projects of a work Mac's local store added, so the Brain screen lists
    /// what was set up there. A local record wins over the brain's one with the same id.
    public func addingProjects(from store: ProjectStore) -> Brain {
        guard store.isLocal else { return self }
        let local = BrainRemove.savedAnswers(in: store).map { saved in
            Project(id: saved.id, answers: saved.answers, brainCommit: ProjectRecords.savedLock(id: saved.id, in: store)?.brainCommit)
        }
        let ids = Set(local.map(\.id))
        var brain = self
        brain.projects = (projects.filter { !ids.contains($0.id) } + local).sorted { $0.id < $1.id }
        return brain
    }

    /// This brain as a planned edit leaves it, for a preview before the edit is written: the
    /// layer's `layer.yaml` read from `text`. nil when the text can't be read as a layer.
    public func replacingLayer(_ name: String, text: String) -> Brain? {
        guard let index = layers.firstIndex(where: { $0.name == name }),
              let parsed = try? LayerManifest.parse(text, folder: layers[index].folder) else { return nil }
        var changed = layers
        changed[index] = parsed.layer
        var brain = Brain(root: root, skills: skills, layers: changed, problems: problems)
        brain.projects = projects
        return brain
    }

    /// This brain with a skill its library doesn't have yet, read from `folder` (where an import
    /// will copy it from), for a preview before the import.
    public func addingSkill(_ name: String, from folder: URL) -> Brain {
        guard !skills.contains(where: { $0.name == name }) else { return self }
        let text = (try? String(contentsOf: folder.appending(path: "SKILL.md"), encoding: .utf8)) ?? ""
        let skill = Skill(name: name, description: Frontmatter.parse(text)["description"] ?? "", folder: folder)
        var brain = Brain(root: root, skills: (skills + [skill]).sorted { $0.name < $1.name }, layers: layers, problems: problems)
        brain.projects = projects
        return brain
    }

    /// Projects that get this layer: picked, or required by a picked layer.
    public func projects(using layer: String) -> [Project] {
        projects.filter { layers(of: $0).contains(layer) }
    }

    /// The project's picked layers and everything they require.
    public func layers(of project: Project) -> [String] {
        let byName = Dictionary(layers.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        var order: [String] = []
        func visit(_ name: String) {
            guard !order.contains(name) else { return }
            order.append(name)  // before its requires, so a cycle stops here
            for required in byName[name]?.requires ?? [] { visit(required) }
        }
        project.answers.layers.forEach(visit)
        return order
    }

    /// nil when there is no folder at `root`.
    public static func load(from root: URL) -> Brain? {
        let fm = FileManager.default
        var isFolder: ObjCBool = false
        guard fm.fileExists(atPath: root.path, isDirectory: &isFolder), isFolder.boolValue else { return nil }

        var problems: [Problem] = []
        let skills = subfolders(of: root.appending(path: "skills")).compactMap { folder -> Skill? in
            let file = folder.appending(path: "SKILL.md")
            guard let text = try? String(contentsOf: file, encoding: .utf8) else { return nil }
            let header = Frontmatter.parse(text)
            return Skill(name: folder.lastPathComponent, description: header["description"] ?? "", folder: folder)
        }

        var layers: [Layer] = []
        for folder in subfolders(of: root.appending(path: "layers")) {
            let name = folder.lastPathComponent
            // AKit Review's roles, scenarios and defaults (docs/design/review.md): not a layer a
            // project picks, and never rendered into a harness's folders.
            if name == Brain.reviewLayer { continue }
            guard let text = try? String(contentsOf: folder.appending(path: "layer.yaml"), encoding: .utf8) else {
                problems.append(Problem(layer: nil, message: "layers/\(name) has no layer.yaml."))
                continue
            }
            do {
                let parsed = try LayerManifest.parse(text, folder: folder)
                layers.append(parsed.layer)
                problems += parsed.problems.map { Problem(layer: name, message: $0) }
            } catch {
                problems.append(Problem(layer: nil, message: "layers/\(name): \(error.message)"))
            }
        }

        problems += validate(layers, skills: Set(skills.map(\.name)))
        // The brain's own records; a work Mac's local ones are not part of the brain.
        let projects = BrainRemove.savedAnswers(in: .brain(root)).map { saved in
            Project(id: saved.id, answers: saved.answers,
                    brainCommit: ProjectRecords.savedLock(id: saved.id, in: .brain(root))?.brainCommit)
        }
        return Brain(root: root, skills: skills, layers: layers, problems: problems, projects: projects)
    }

    // MARK: - Checks across layers

    static func validate(_ layers: [Layer], skills: Set<String>) -> [Problem] {
        let byName = Dictionary(layers.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        var problems: [Problem] = []

        for layer in layers {
            func add(_ message: String) { problems.append(Problem(layer: layer.name, message: message)) }

            for name in layer.requires where byName[name] == nil { add("Requires “\(name)”, which doesn't exist.") }
            for name in layer.conflicts where byName[name] == nil { add("Conflicts with “\(name)”, which doesn't exist.") }
            // Everything this layer pulls in must be selectable together.
            let closure = requiredClosure(of: layer.name, in: byName)
            for member in closure.sorted() {
                for name in byName[member]?.conflicts ?? [] where closure.contains(name) {
                    add(member == layer.name ? "Conflicts with “\(name)”, which it requires itself."
                        : name == layer.name ? "Requires “\(member)”, which conflicts with this layer."
                        : "Requires “\(member)”, which conflicts with “\(name)” that this layer also needs.")
                }
            }

            for id in duplicates(layer.fields.map(\.id)) { add("Field “\(id)” is declared twice.") }
            for id in layer.fields.map(\.id) where builtInFields.contains(id) { add("Field “\(id)” is built in; pick another id.") }
            for name in duplicates(layer.skills.map(\.name)) { add("Skill “\(name)” is listed twice.") }
            for skill in layer.skills where !skills.contains(skill.name) { add("Skill “\(skill.name)” is not in skills/.") }

            for file in layer.files {
                if let problem = templateProblem(file.template, in: layer) { add(problem) }
            }

            // A `when` may use this layer's fields, fields of layers it requires, and built-ins.
            let visible = builtInFields.union(closure.flatMap { byName[$0]?.fields.map(\.id) ?? [] })
            let conditions = layer.skills.flatMap(\.when) + layer.files.flatMap(\.when)
            for field in Set(conditions.map(\.field)).sorted() where !visible.contains(field) {
                add("when uses “\(field)”, which is not a field of this layer or the layers it requires.")
            }
        }

        for cycle in cycles(in: byName) {
            problems.append(Problem(layer: cycle[0], message: "requires goes in a circle: \(cycle.joined(separator: " → ")) → \(cycle[0])."))
        }
        return problems
    }

    /// The layer and everything it requires, directly or not.
    public static func requiredClosure(of name: String, in layers: [String: Layer]) -> Set<String> {
        var seen: Set<String> = []
        var queue = [name]
        while let next = queue.popLast() {
            guard seen.insert(next).inserted else { continue }
            queue += layers[next]?.requires ?? []
        }
        return seen
    }

    /// `requires` cycles, each starting from its alphabetically first layer. Every layer
    /// is walked once, so a cycle is reported through the first path that reaches it.
    static func cycles(in layers: [String: Layer]) -> [[String]] {
        var done: Set<String> = []
        var path: [String] = []
        var found: Set<[String]> = []
        func walk(_ name: String) {
            if let start = path.firstIndex(of: name) {
                let cycle = Array(path[start...])
                let first = cycle.indices.min { cycle[$0] < cycle[$1] } ?? 0
                found.insert(Array(cycle[first...] + cycle[..<first]))
                return
            }
            guard !done.contains(name) else { return }
            path.append(name)
            for next in layers[name]?.requires ?? [] where layers[next] != nil { walk(next) }
            path.removeLast()
            done.insert(name)
        }
        for name in layers.keys.sorted() { walk(name) }
        return found.sorted { $0.joined() < $1.joined() }
    }

    /// A template must be a regular file inside the layer's `templates/`, also after
    /// following symlinks, so a render never copies files from elsewhere.
    static func templateProblem(_ template: String, in layer: Layer) -> String? {
        let url = layer.templates.appending(path: template)
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder) else {
            return "Template “\(template)” is missing in templates/."
        }
        if isFolder.boolValue { return "Template “\(template)” is a folder, not a file." }
        let real = url.resolvingSymlinksInPath().path
        guard real.hasPrefix(layer.templates.resolvingSymlinksInPath().path + "/") else {
            return "Template “\(template)” points outside templates/."
        }
        return nil
    }

    private static func duplicates(_ items: [String]) -> [String] {
        var seen: Set<String> = [], dup: [String] = []
        for item in items where !seen.insert(item).inserted && !dup.contains(item) { dup.append(item) }
        return dup
    }

    private static func subfolders(of folder: URL) -> [URL] {
        let items = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles)) ?? []
        return items
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }
}
