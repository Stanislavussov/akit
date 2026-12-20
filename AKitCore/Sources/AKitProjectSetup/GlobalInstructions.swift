import AKitBrain
import AKitFoundation
import AKitHarnesses
import AKitInstructions
import AKitModel
import Foundation

/// The core layer's AGENTS.md text and its block in each harness's global file, edited through
/// the brain:
///
/// ```
/// core text ──editing (diff, commit)──▶ brain ──home blocks (diff, apply)──▶ ~/.claude/CLAUDE.md, Pi's AGENTS.md
/// ```
// @FIXME: Only Corrections' Apply… to Global Instructions calls the editing and home blocks since
// the Global Instructions screen was removed (2026-12-20); they go with Corrections in step 3 of
// the module review, and `sightings` (akit instructions seen) is what stays.
public enum GlobalInstructions {
    public struct Failure: Error, LocalizedError {
        public let message: String
        public var errorDescription: String? { message }
    }

    /// Another tool's marker line (`<!-- NAME:START -->` / `<!-- NAME:END -->`), not AKit's.
    static func marker(_ line: String) -> (name: String, start: Bool)? {
        guard line.hasPrefix("<!--"), line.hasSuffix("-->") else { return nil }
        let parts = line.dropFirst(4).dropLast(3).trimmingCharacters(in: .whitespaces).split(separator: ":")
        guard parts.count == 2, let name = parts.first.map(String.init), !name.isEmpty, name.lowercased() != "akit",
              name.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }) else { return nil }
        switch parts[1].uppercased() {
        case "START": return (name, true)
        case "END": return (name, false)
        default: return nil
        }
    }

    /// The text has a block marker of AKit or of another tool on a line of its own.
    static func hasMarkers(_ text: String) -> Bool {
        InstructionText.lines(text).contains { raw in
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return line == InstructionText.akitStart || line == InstructionText.akitEnd || marker(line) != nil
        }
    }

    /// The home render with core only, as Update Home Folder would plan it.
    static func plan(context: SkillMove.Context, brain: Brain) -> ProjectSetup.Plan {
        var answers = ProjectRecords.savedAnswers(id: context.homeID, in: context.store) ?? ProjectAnswers(targets: context.targets)
        answers.layers = ["core"]
        return ProjectSetup.plan(project: context.env.homeDirectory, id: context.homeID, answers: answers, brain: brain, store: context.store,
                                 forHome: true, piAgentDirSetting: context.piAgentDirSetting,
                                 rememberPiAgentDir: context.rememberPiAgentDir, env: context.env)
    }

    // MARK: - Editing

    /// Edit…: the core text before and after, as a diff.
    public struct EditPlan: Sendable {
        public let before: String
        public let after: String
        public var lines: [TextDiff.Line] { TextDiff.lines(from: before, to: after) }
        public var isChange: Bool { before != after }
    }

    public static func editing(to text: String, brain: Brain) throws(Failure) -> EditPlan {
        guard let core = brain.layers.first(where: { $0.name == "core" }) else { throw Failure(message: "The brain has no core layer.") }
        if LayerEditor.agentsFile(of: core) == nil, core.files.contains(where: { $0.to == "AGENTS.md" }) {
            throw Failure(message: "The core layer sends its AGENTS.md text only under a when: condition. Edit the layer by hand.")
        }
        let after = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if hasMarkers(after) {
            throw Failure(message: "The text has a block marker line (<!-- …:START --> or <!-- …:END -->, AKit's or another tool's). Take it out: each tool writes its own markers.")
        }
        return EditPlan(before: LayerEditor.details(of: core).agentsSection, after: after)
    }

    /// Step 1: the new text in core (a commit). Refused when core's text changed since the plan.
    public static func commit(_ plan: EditPlan, brain: Brain, env: HarnessEnvironment) async throws(Failure) {
        guard plan.isChange else { return }
        guard let fresh = Brain.load(from: brain.root), let core = fresh.layers.first(where: { $0.name == "core" }) else {
            throw Failure(message: "The brain at \(brain.root.path) can't be read.")
        }
        var details = LayerEditor.details(of: core)
        guard details.agentsSection == plan.before else {
            throw Failure(message: "The core layer's AGENTS.md text changed since the preview. Look at the preview again.")
        }
        details.agentsSection = plan.after
        do {
            try await LayerEditor.update("core", to: details, in: fresh, env: env)
        } catch {
            throw Failure(message: error.message)
        }
    }

    /// Step 2's preview: every change of a core block in the global files, as diffs. Other home
    /// changes (skills) are left for Update Home Folder.
    public struct HomeBlocks: Sendable {
        public struct Diff: Identifiable, Sendable {
            public let path: String
            public let lines: [TextDiff.Line]
            public var id: String { path }
        }

        public let diffs: [Diff]
        public let warnings: [String]
        let home: ProjectSetup.Plan?
        let paths: Set<String>
        let brain: Brain?

        public var canApply: Bool { home != nil && !paths.isEmpty }
    }

    public static func homeBlocks(context: SkillMove.Context, brainRoot: URL) -> HomeBlocks {
        let home = context.env.homeDirectory
        guard let brain = Brain.load(from: brainRoot) else {
            return HomeBlocks(diffs: [], warnings: ["The brain can't be read again."], home: nil, paths: [], brain: nil)
        }
        let homePlan = plan(context: context, brain: brain)
        let changed = homePlan.changes.filter { $0.block && $0.kind != .same }
        let url: (String) -> URL = { $0.hasPrefix("/") ? URL(filePath: $0) : home.appending(path: $0) }
        var warnings = homePlan.render.warnings
        if !homePlan.canApply { warnings += homePlan.render.errors + homePlan.blockers }
        return HomeBlocks(diffs: changed.map { HomeBlocks.Diff(path: FileWalk.tilde(url($0.path), home: home),
                                                               lines: TextDiff.lines(from: $0.oldText ?? "", to: $0.newText ?? "")) },
                          warnings: warnings, home: homePlan.canApply ? homePlan : nil, paths: Set(changed.map(\.path)), brain: brain)
    }

    /// Step 2: the blocks are written (backup first; refused when a file changed since the preview).
    public static func applyHome(_ blocks: HomeBlocks, context: SkillMove.Context,
                                 trash: @escaping (URL) throws -> URL? = Trash.move,
                                 hold: SkillMove.Hold = { _, work in try await work() }) async throws(Failure) {
        guard let homePlan = blocks.home, let brain = blocks.brain, !blocks.paths.isEmpty else {
            throw Failure(message: "No global file takes the core block now. Brain → core → Update Home Folder… shows why.")
        }
        if let path = ProjectSetup.changedSincePreview(homePlan, paths: blocks.paths) {
            throw Failure(message: "~/\(path) changed since the preview. Look at the preview again.")
        }
        let excluded = Set(homePlan.changes.map(\.path)).subtracting(blocks.paths)
        let home = context.env.homeDirectory, env = context.env
        do {
            _ = try await hold(homePlan.id) {
                try await ProjectSetup.apply(homePlan, excluding: excluded, deferring: excluded, brain: brain, home: home, env: env, trash: trash)
            }
        } catch {
            throw Failure(message: "The global files were not updated: \(error.localizedDescription) Brain → core → Update Home Folder… finishes it.")
        }
    }
}
