import AKitBrain
import AKitFoundation
import AKitHarnesses
import Foundation

/// `akit import skills …`, `akit layer new …` and `akit layer skill add …`: Brain → Import skills,
/// New Layer… and Edit Layer's Add Skills from the terminal, through the core functions the app
/// calls (agent-first.md, AF7 as changed by AF8–AF10).
extension AKitCLI {
    static let importUsage = """
        akit import — copy skills into the brain (Brain → Import skills)

          akit import skills [NAME…|--all] [--from DIR] [--layer LAYER] [--mode auto|manual] [--json] [--yes]
                                          Copy skills from DIR (default ~/.agents/skills) into the
                                          brain's skills/ and list them in LAYER (default core) in the
                                          mode (default manual); one brain commit. Without NAME or
                                          --all it only lists what it found. The originals stay where
                                          they are until akit apply renders the layer over them.

        Without --yes the import is only shown. --json prints the same as JSON.
        """

    static let layerUsage = """
        akit layer — make a layer or list skills in one (Brain → New Layer…, Edit Layer → Add Skills)

          akit layer new NAME [--description TEXT] [--requires LAYER[,LAYER…]] [--yes]
                                          An empty layer in the brain, committed
          akit layer skill add LAYER SKILL… --mode auto|manual [--yes]
                                          List brain skills (akit skills) in the layer, committed

        Without --yes a change is only shown. akit plan and akit apply render the layer afterwards.
        """

    /// What `akit import skills --json` prints.
    struct ImportShown: Encodable {
        struct Candidate: Encodable {
            let name: String
            /// `new`, `same` or `different` (a different copy is in the brain: never imported).
            let state: String
            let status: String
            /// Where it was installed from, e.g. `owner/repo`.
            let source: String?
            let inLayer: Bool
            /// Files that are not copied, with the reason.
            let skipped: [String]
        }

        let brain: String
        let from: String
        let layer: String
        let mode: String
        let candidates: [Candidate]
        /// The skills the import takes (with --yes, took).
        let chosen: [String]
        /// After --yes: the skills copied into the brain (the others were only listed in the layer).
        let copied: [String]?
    }

    // MARK: - akit import skills

    static func importSkills(_ arguments: [String], env: HarnessEnvironment, cwd: URL, out: (String) -> Void) async throws -> Int32 {
        var args = Arguments(arguments)
        if args.isEmpty || args.flag("--help") || args.flag("-h") {
            out(importUsage)
            return 0
        }
        let json = args.flag("--json"), yes = args.flag("--yes"), all = args.flag("--all")
        let brainText = args.value("--brain"), fromText = args.value("--from"), layer = args.value("--layer") ?? "core"
        let mode = try layerMode(args.value("--mode")) ?? .manual
        guard args.positional() == "skills" else { throw Failure(message: "Import what? akit import skills [NAME…|--all] ….") }
        var names: [String] = []
        while let name = args.positional() { names.append(name) }
        try args.finish()
        let named = all || !names.isEmpty
        if all, !names.isEmpty { throw Failure(message: "Name the skills or give --all, not both.") }
        if yes, !named { throw Failure(message: importHint(yes: false, named: false)) }

        let home = env.homeDirectory
        let plan = try importPlan(brain: brainText, from: fromText, layer: layer, mode: mode, env: env, cwd: cwd)
        let chosen = try importChoice(plan, names: names, all: all, home: home)
        let text = importText(plan, chosen: chosen, layerAfter: try BrainImport.layerAfter(plan, importing: chosen), home: home)
        guard yes, !chosen.isEmpty else {
            out(json ? encode(importShown(plan, chosen: chosen, copied: yes ? [] : nil, home: home)) : text + "\n" + importHint(yes: yes, named: named))
            return 0
        }
        let copied = try await BrainImport.apply(plan, importing: chosen, env: env)
        let done = "Imported \(count(chosen.count, "skill")) into the \(layer) layer, committed. akit plan shows what akit apply would change."
        out(json ? encode(importShown(plan, chosen: chosen, copied: copied, home: home)) : text + "\n" + done)
        return 0
    }

    static func importHint(yes: Bool, named: Bool) -> String {
        if yes { return "Nothing to import." }
        return named ? "Run again with --yes to import them." : "Name the skills to import (akit import skills NAME…), or --all."
    }

    /// The import of every skill in `--from` into `--layer`, which must exist: an import never makes a layer.
    static func importPlan(brain brainText: String?, from fromText: String?, layer: String, mode: LayerSkill.Mode, env: HarnessEnvironment,
                           cwd: URL) throws -> BrainImport.Plan {
        let home = env.homeDirectory
        let root = try brainText.map { resolve($0, cwd: cwd, env: env) } ?? Brain.root(env: env)
        let brain = try loadedBrain(root, home: home)
        guard brain.layers.contains(where: { $0.name == layer }) else {
            throw Failure(message: "No layer named \(layer). akit layers lists them; akit layer new \(layer) makes it.")
        }
        let from = fromText.map { resolve($0, cwd: cwd, env: env) } ?? BrainImport.defaultSource(home: home)
        guard FileWalk.isDirectory(from) else { throw Failure(message: "\(FileWalk.tilde(from, home: home)) is not a folder.") }
        return BrainImport.plan(from: from, into: root, layer: layer, mode: mode, env: env)
    }

    /// The skills an import takes: the named ones, or with --all every one that can be imported, as
    /// the Import sheet preselects them. A name that isn't found, or whose brain copy differs, is refused.
    static func importChoice(_ plan: BrainImport.Plan, names: [String], all: Bool, home: URL) throws -> [String] {
        let importable = plan.candidates.filter { $0.state != .different && !$0.isDone }.map(\.name)
        if all { return importable }
        for name in names {
            guard let candidate = plan.candidates.first(where: { $0.name == name }) else {
                throw Failure(message: "No skill \(name) in \(FileWalk.tilde(plan.source, home: home)).")
            }
            if candidate.state == .different {
                throw Failure(message: "The brain has a different skills/\(name). Compare the two, or remove one first.")
            }
        }
        return names.filter(importable.contains)
    }

    static func importText(_ plan: BrainImport.Plan, chosen: [String], layerAfter: String, home: URL) -> String {
        let source = FileWalk.tilde(plan.source, home: home)
        guard !plan.candidates.isEmpty else { return "No skills in \(source)." }
        var lines = ["Import from \(source) into the \(plan.layer) layer (\(plan.mode.rawValue)) of \(FileWalk.tilde(plan.brainRoot, home: home)):"]
        for candidate in plan.candidates {
            let origin = candidate.source.map { " (installed from \($0))" } ?? ""
            lines.append("  \(importMark(candidate, chosen: chosen)) \(candidate.name): \(candidate.status(layer: plan.layer))\(origin)")
            if !candidate.skipped.isEmpty { lines.append("      not copied: \(candidate.skipped.joined(separator: ", "))") }
        }
        if layerAfter != plan.layerBefore {
            lines.append("layers/\(plan.layer)/layer.yaml:")
            lines += TextDiff.unified(TextDiff.lines(from: plan.layerBefore, to: layerAfter)).map { "  " + $0 }
        }
        return lines.joined(separator: "\n")
    }

    /// `[x]` taken, `[ ]` could be taken, ` - ` can't be (a different copy, or already imported).
    static func importMark(_ candidate: BrainImport.Candidate, chosen: [String]) -> String {
        if chosen.contains(candidate.name) { return "[x]" }
        let canTake = candidate.state != .different && !candidate.isDone
        return canTake ? "[ ]" : " - "
    }

    static func importShown(_ plan: BrainImport.Plan, chosen: [String], copied: [String]?, home: URL) -> ImportShown {
        let candidates = plan.candidates.map {
            ImportShown.Candidate(name: $0.name, state: String(describing: $0.state), status: $0.status(layer: plan.layer), source: $0.source,
                                  inLayer: $0.inLayer, skipped: $0.skipped)
        }
        return ImportShown(brain: FileWalk.tilde(plan.brainRoot, home: home), from: FileWalk.tilde(plan.source, home: home), layer: plan.layer,
                           mode: plan.mode.rawValue, candidates: candidates, chosen: chosen, copied: copied)
    }

    // MARK: - akit layer

    static func layerCommand(_ arguments: [String], env: HarnessEnvironment, cwd: URL, out: (String) -> Void) async throws -> Int32 {
        var args = Arguments(arguments)
        if args.isEmpty || args.flag("--help") || args.flag("-h") {
            out(layerUsage)
            return 0
        }
        let yes = args.flag("--yes"), json = args.flag("--json")
        let brainText = args.value("--brain"), description = args.value("--description"), requires = args.value("--requires")
        let modeText = args.value("--mode")
        let action = args.positional()
        let isSkillAdd = action == "skill" && args.positional() == "add"
        var words: [String] = []
        while let word = args.positional() { words.append(word) }
        try args.finish()
        guard action == "new" || isSkillAdd else { throw Failure(message: "Unknown “akit layer \(action ?? "")”. Run akit layer --help.") }
        try refuse([(json, "--json")], command: "layer")
        let brain = try loadedBrain(try brainText.map { resolve($0, cwd: cwd, env: env) } ?? Brain.root(env: env), home: env.homeDirectory)
        if isSkillAdd {
            try refuse([(description != nil, "--description"), (requires != nil, "--requires")], command: "layer skill add")
            return try await addToLayer(words, mode: modeText, brain: brain, yes: yes, env: env, out: out)
        }
        try refuse([(modeText != nil, "--mode")], command: "layer new")
        return try await newLayer(words, description: description, requires: requires, brain: brain, yes: yes, env: env, out: out)
    }

    /// `akit layer new NAME`: the layer.yaml `LayerWriter.create` writes, then with --yes the layer.
    static func newLayer(_ words: [String], description: String?, requires: String?, brain: Brain, yes: Bool, env: HarnessEnvironment,
                         out: (String) -> Void) async throws -> Int32 {
        guard words.count == 1 else { throw Failure(message: "Name the layer: akit layer new NAME.") }
        let draft = LayerWriter.Draft(name: words[0], description: description ?? "", requires: requires.map(list) ?? [])
        if let problem = LayerWriter.nameProblem(draft.name, in: brain) { throw Failure(message: problem) }
        let unknown = draft.requires.filter { name in !brain.layers.contains { $0.name == name } }
        if !unknown.isEmpty { throw Failure(message: "No layer named \(unknown.joined(separator: ", ")). akit layers lists them.") }
        let added = try LayerWriter.manifest(draft).split(separator: "\n").map { "  + \($0)" }
        out((["Create layers/\(draft.name)/layer.yaml in \(FileWalk.tilde(brain.root, home: env.homeDirectory)), committed:"] + added)
            .joined(separator: "\n"))
        guard yes else {
            out("Run again with --yes to create it.")
            return 0
        }
        try await LayerWriter.create(draft, in: brain, env: env)
        out("Created layer \(draft.name), committed. akit layer skill add \(draft.name) SKILL… --mode auto|manual lists skills in it.")
        return 0
    }

    /// `akit layer skill add LAYER SKILL…`: the layer.yaml diff, then with --yes `LayerEditor.addSkills`.
    static func addToLayer(_ words: [String], mode modeText: String?, brain: Brain, yes: Bool, env: HarnessEnvironment,
                           out: (String) -> Void) async throws -> Int32 {
        guard words.count >= 2 else { throw Failure(message: "akit layer skill add LAYER SKILL… --mode auto|manual.") }
        guard let mode = try layerMode(modeText) else { throw Failure(message: "Give the mode: --mode auto or --mode manual.") }
        let name = words[0], skills = Array(words.dropFirst())
        guard let layer = brain.layers.first(where: { $0.name == name }) else {
            throw Failure(message: "No layer named \(name). akit layers lists them; akit layer new \(name) makes it.")
        }
        let missing = skills.filter { skill in !brain.skills.contains { $0.name == skill } }
        if !missing.isEmpty {
            throw Failure(message: "Not in the brain's skills/: \(missing.joined(separator: ", ")). akit import skills copies them in.")
        }
        let edit = try LayerEditor.layerWithSkills(skills, mode: mode, in: layer)
        let diff = TextDiff.unified(TextDiff.lines(from: edit.before, to: edit.after)).map { "  " + $0 }
        out((["layers/\(name)/layer.yaml, committed:"] + diff).joined(separator: "\n"))
        guard yes else {
            out("Run again with --yes to add \(skills.count == 1 ? "it" : "them").")
            return 0
        }
        try await LayerEditor.addSkills(skills, mode: mode, toLayer: name, in: brain, env: env)
        out("Added \(skills.joined(separator: ", ")) to layer \(name) (\(mode.rawValue)), committed. akit plan shows what akit apply would render.")
        return 0
    }

    /// `--mode auto|manual`; nil when not given.
    static func layerMode(_ text: String?) throws -> LayerSkill.Mode? {
        guard let text else { return nil }
        guard let mode = LayerSkill.Mode(rawValue: text), mode != .off else { throw Failure(message: "--mode is auto or manual.") }
        return mode
    }

    static func loadedBrain(_ root: URL, home: URL) throws -> Brain {
        guard let brain = Brain.load(from: root) else {
            throw Failure(message: "No brain at \(FileWalk.tilde(root, home: home)). akit init makes one.")
        }
        return brain
    }
}
