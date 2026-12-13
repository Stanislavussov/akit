import AKitAttention
import AKitBrain
import AKitCorrections
import AKitDoctor
import AKitErrorAnalysis
import AKitFoundation
import AKitHarnesses
import AKitInsights
import AKitInstructions
import AKitKnowledge
import AKitLab
import AKitMCP
import AKitModel
import AKitProjectSetup
import AKitSessions
import AKitSkills
import AKitSkillsSh
import AKitUsage
import Foundation
import Observation

/// App state. Screens only read it and call its methods.
@MainActor
@Observable
final class AppModel {
    private(set) var installations: [HarnessInstallation] = []
    private(set) var versions: [HarnessID: String] = [:]
    private(set) var skills: [Skill] = []
    /// Pi packages from Pi's global settings and the known projects' `.pi/settings.json`.
    private(set) var piPackages: [PiPackage] = []
    /// What reading them left out (repeated entries, limits), for the Overview.
    private(set) var piPackageNotes: [String] = []
    /// Per project path: ids of global Pi package skills a session there doesn't load.
    private(set) var piHiddenSkills: [String: Set<String>] = [:]
    /// Each skill's switch per harness (Claude Code's skillOverrides, Pi's skills entries).
    private(set) var skillStates: [Skill.ID: [HarnessID: SkillSwitchReading]] = [:]
    /// A skill switch change shown in its sheet until Apply or Cancel.
    var skillSwitchRequest: SkillSwitchRequest?
    /// Why a skill switch change couldn't be planned (shown in an alert).
    var skillSwitchError: String?
    /// A model invocation change (Auto / Manual) waiting in its sheet, and why one couldn't be planned.
    var skillInvocationRequest: SkillInvocationRequest?
    var skillInvocationError: String?
    /// Every global skill Manual (or Auto) at once, waiting in its sheet.
    var globalInvocationRequest: GlobalInvocationRequest?
    /// Saved conversations of all installed harnesses, newest first.
    private(set) var sessions: [SessionSummary] = []
    /// Flow step sessions of the projects (tag `flow`): listed in Sessions behind the Flow Steps
    /// filter only, never in `sessions`, so nothing else counts them (D27).
    private(set) var flowSessions: [SessionSummary] = []
    /// The person's ratings of runs (`akit rate`, Pi's ⌥G / ⌥X / ⌥R), by session log path.
    private(set) var ratings: [String: [Ratings.Rating]] = [:]
    /// Session folder (`SessionSummary.project` path) → project id, worktrees under their
    /// repository (from the last scan). Folders without a project are missing.
    private(set) var sessionProjects: [String: String] = [:]
    /// Project folders the harnesses know about plus those found in `projectRoots`.
    private(set) var projects: [URL] = []
    /// MCP servers from the config files of all installed harnesses.
    private(set) var mcpServers: [MCPServer] = []
    /// MCP config files that couldn't be read (file: reason).
    private(set) var mcpProblems: [String] = []
    /// Places a new MCP server can be written to (from the last scan).
    private(set) var mcpWriteTargets: [MCPWriteTarget] = []
    /// Each server's switch per harness: off everywhere, the folders it is off in.
    private(set) var mcpStates: [MCPServer.ID: [HarnessID: MCPSwitches.Status]] = [:]
    /// claude.ai connectors all off (`disableClaudeAiConnectors`); nil when the settings can't be read.
    private(set) var connectorsOff: Bool? = false
    /// The last connection check of each server, by `MCPCheckResult.id` (`~/.akit/mcp-checks.json`).
    var mcpChecks: [String: MCPCheckResult] = [:]
    /// Checks running now, by the same id.
    var mcpChecking: Set<String> = []
    /// Why a fix (Sign In…) failed, by the same id; cleared by the next try.
    var mcpFixErrors: [String: String] = [:]
    /// An MCP switch change shown in its sheet (with a project choice first for Off in Project…).
    var mcpSwitchRequest: MCPSwitchRequest?

    /// What the Insights screen last loaded, by scope: shown at once when it comes back, while it
    /// loads again. Not observed: only the screen reads it, when it loads.
    @ObservationIgnored var insightsLoads: [InsightsScope: InsightsLoad] = [:]

    /// Sidebar section shown in the window.
    var section: SidebarSection? = DebugSnapshot.options?.section ?? .attention
    /// Search Knowledge… (⇧⌘F) is open over the screen. Snapshots: `--tab knowledge-search --query <words>`.
    var knowledgeSearchShown = DebugSnapshot.options?.tab == "knowledge-search"
    /// A skill the Skills screen should select when it appears (set by "Show in Skills").
    var revealSkill: Skill.ID?
    /// A session the Sessions screen should select and scroll to (Insights → Stuck Loops → Show).
    var revealSession: SessionReveal?
    /// Which skills the Skills screen lists: all, only global ones, or what one project sees.
    var skillsFilter: SkillsFilter = .initial
    /// Skills screen: only skills this harness sees (`HarnessID.rawValue`); nil = every harness.
    var skillsHarness: String? = DebugSnapshot.options?.harness
    /// MCP screen filters, same meaning as the Skills ones.
    var mcpFilter: SkillsFilter = .initial
    var mcpHarness: String? = DebugSnapshot.options?.harness

    /// A Lab run the Lab screen should select when it appears (set by "Show Review").
    var revealLabRun: String?
    /// An error analysis batch the Reports tab should open when it appears (set by "Open Report").
    var revealBatch: String?

    /// A brain skill the Brain screen should select when it appears (set by "Show in Brain").
    var revealBrainSkill: String?
    /// A layer whose set Error Analysis → Evals should show when it appears (set by Brain's
    /// "Show in Error Analysis" and "Edit in Set…").
    var revealLayerSet: String?

    /// What the Attention screen lists, problems first (docs/design/attention.md), and what the
    /// person dismissed there; read again every 30 seconds (`watchAttention`).
    var attention: [AttentionItem] = []
    var attentionDismissals = AttentionDismissals()
    /// An Error Analysis tab to show when it appears (Attention → Open).
    var revealAnalysisTab: String?
    /// A flow run the Runs screen should select (Attention → Open).
    var revealFlowRun: String?
    /// The MCP server whose check has this key (`MCPCheckResult.id`), for the MCP Servers screen.
    var revealMCPCheck: String?
    /// A brain layer the Brain screen should select (Attention → Open).
    var revealBrainLayer: String?

    /// Opens Error Analysis → Evals on the layer's set.
    func showLayerSet(_ layer: String) {
        revealLayerSet = layer
        section = .analysis
    }

    /// Opens the Brain screen on this brain skill.
    func showBrainSkill(_ name: String) {
        revealBrainSkill = name
        section = .brain
    }

    /// Opens the Skills screen on the skill in this folder.
    func showSkill(inFolder folder: URL) {
        guard let skill = skill(inFolder: folder) else { return }
        if case .project(let url) = skill.scope {
            skillsFilter = .project(url)
        } else if skillsFilter == .global, skill.scope != .global {
            skillsFilter = .all
        }
        revealSkill = skill.id
        section = .skills
    }
    private(set) var isScanning = false
    private(set) var lastScan: Date?

    /// Folders searched for projects (`~/Projects` by default). Saved in `~/.akit/config.json`,
    /// which the `akit` command reads too (agent-first.md, step 1); per machine, so work and home
    /// can differ.
    var projectRoots: [String] {
        didSet {
            let roots = projectRoots == ProjectFinder.defaultRoots ? nil : projectRoots
            saveConfig { $0.projectRoots = roots }
        }
    }

    /// Brain repo folder (`~/.akit/registry` by default). Saved like `projectRoots`.
    var brainPath: String {
        didSet {
            let brain = brainPath == Self.defaultBrainPath ? nil : brainPath
            saveConfig { $0.brain = brain }
            // The watched folders follow the brain.
            if setupWatcher != nil { watchSetup() }
        }
    }
    /// Set when `~/.akit/config.json` can't be read or written; Settings shows it.
    private(set) var configError: String?
    /// Config writes this app queued; `followDisk` drops a read a newer change here outdates.
    private var configWrites = 0
    /// Rescans about a second after the setup's files change (agent-first.md, step 2).
    private var setupWatcher: SetupWatcher?
    var brainRoot: URL { HarnessEnvironment.current.expand(brainPath) }
    /// The brain repo from the last scan; nil when there is no folder at `brainPath`.
    private(set) var brain: Brain?
    /// Brain project ids → their folders on this Mac (from the last scan).
    private(set) var brainProjectFolders: [String: URL] = [:]
    /// Brain project ids → the git checkout whose top is their folder (from the last scan);
    /// missing when the folder is not the top of one.
    private(set) var brainProjectCheckouts: [String: GitCheckout] = [:]
    /// How each of your skills relates to the brain: rendered copy, same name, or not in it.
    private(set) var brainLinks: [Skill.ID: BrainLink] = [:]

    /// This Mac's role, from `~/.akit/machine.json` (shared with the `akit` command); reread on refresh.
    private(set) var machine = MachineProfile.load(home: HarnessEnvironment.current.homeDirectory)

    /// Saves this Mac's role and returns notes for the user; the file, not this copy,
    /// decides where answers go.
    func setMachine(_ profile: MachineProfile) throws -> [String] {
        let notes = try MachineProfile.change(to: profile, brain: brainRoot, home: HarnessEnvironment.current.homeDirectory)
        machine = profile
        return notes
    }

    /// The brain's own git name and email (its `.git/config`); nil when the brain is not a git repo.
    private(set) var brainIdentity: BrainGit.Identity?

    /// A work Mac whose brain has no name or email of its own: AKit refuses to commit there.
    var brainIdentityMissing: Bool { machine.isWork && brainIdentity?.isComplete == false }

    /// Saves the name and email the brain's commits carry, in the brain's own git settings on this Mac.
    func setBrainIdentity(name: String, email: String) async throws {
        let root = brainRoot
        do {
            brainIdentity = try await BrainGit.setOwnIdentity(name: name, email: email, brain: root, env: .current)
        } catch {
            // The name may be saved and the email not: show what is there now.
            brainIdentity = await BrainGit.ownIdentity(brain: root, env: .current)
            throw error
        }
    }

    /// Where project answers and locks are kept on this Mac: the brain, or a local folder on a work Mac.
    /// Apply checks the file again, so a role changed by `akit machine` meanwhile can't slip through.
    var projectStore: ProjectStore {
        ProjectStore.current(brain: brainRoot, home: HarnessEnvironment.current.homeDirectory, machine: machine)
    }

    /// Creates an empty brain repo at `brainPath` (folder layout, `core` layer, first commit).
    func createBrain() async throws {
        try await BrainSetup.create(at: brainRoot, env: .current)
        await refresh()
    }

    /// What importing skills from `source` (default `~/.agents/skills`) into a brain layer would do. Only reads.
    func brainImportPlan(from source: URL? = nil, layer: String = "core", mode: LayerSkill.Mode = .manual) async -> BrainImport.Plan? {
        guard let brain else { return nil }
        let env = HarnessEnvironment.current
        return await Task.detached {
            BrainImport.plan(from: source ?? BrainImport.defaultSource(home: env.homeDirectory), into: brain.root,
                             layer: layer, mode: mode, env: env)
        }.value
    }

    /// Copies the chosen skills into the brain, lists them in core and commits, then rescans.
    func importIntoBrain(_ plan: BrainImport.Plan, names: [String]) async throws {
        defer { Task { await refresh() } }
        try await BrainImport.apply(plan, importing: names, env: .current)
    }

    /// Where AKit's own skills (/akit, /akit-context) stand in the brain. Only reads.
    func builtInSkillsPlan() async -> BuiltInSkills.Plan? {
        guard let root = brain?.root else { return nil }
        return await Task.detached { try? BuiltInSkills.plan(brain: root) }.value
    }

    /// Adds the chosen AKit skills to core or updates their copies (one brain commit), then rescans.
    func applyBuiltInSkills(_ plan: BuiltInSkills.Plan, names: [String], modes: [String: LayerSkill.Mode]) async throws {
        defer { Task { await refresh() } }
        try await oneLayerEditAtATime { _ in
            try await BuiltInSkills.apply(plan, names: names, modes: modes, env: .current)
        }
    }

    /// Adds a layer to the brain from the New Layer form and commits it, then rescans.
    func createLayer(_ draft: LayerWriter.Draft) async throws {
        guard let brain else {
            throw NSError(domain: "AKit", code: 4, userInfo: [NSLocalizedDescriptionKey: "The brain is not loaded."])
        }
        defer { Task { await refresh() } }
        try await LayerWriter.create(draft, in: brain, env: .current)
    }

    /// Removes a layer (to the Trash, committed); returns the projects to re-apply.
    func removeLayer(_ name: String) async throws -> [String] {
        guard let brain else { throw Self.noBrain }
        defer { Task { await refresh() } }
        return try await BrainRemove.removeLayer(name, in: brain, env: .current)
    }

    /// Removes a skill from the brain's library (to the Trash, committed).
    func removeSkill(_ name: String) async throws {
        guard let brain else { throw Self.noBrain }
        defer { Task { await refresh() } }
        try await BrainRemove.removeSkill(name, in: brain, env: .current)
    }

    /// Takes a skill out of one layer's skills list (committed).
    func removeSkill(_ skill: String, fromLayer layer: String) async throws {
        defer { Task { await refresh() } }
        try await oneLayerEditAtATime { brain in try await BrainRemove.removeSkill(skill, fromLayer: layer, in: brain, env: .current) }
    }

    /// Lists brain skills in a layer with one mode (committed).
    func addSkills(_ names: [String], mode: LayerSkill.Mode, toLayer layer: String) async throws {
        defer { Task { await refresh() } }
        try await oneLayerEditAtATime { brain in try await LayerEditor.addSkills(names, mode: mode, toLayer: layer, in: brain, env: .current) }
    }

    /// Sets how a layer brings one of its skills (committed).
    func setMode(_ mode: LayerSkill.Mode, ofSkill skill: String, inLayer layer: String) async throws {
        defer { Task { await refresh() } }
        try await oneLayerEditAtATime { brain in try await LayerEditor.setMode(mode, ofSkill: skill, inLayer: layer, in: brain, env: .current) }
    }

    /// Writes a layer's description, requires and AGENTS.md section (committed).
    func updateLayer(_ name: String, to details: LayerEditor.Details) async throws {
        defer { Task { await refresh() } }
        try await oneLayerEditAtATime { brain in try await LayerEditor.update(name, to: details, in: brain, env: .current) }
    }

    /// Knowledge → Pi Template…: commits the base's pending edits, then writes the previewed core
    /// layer section for Pi only (one brain commit); in line with the other layer edits.
    func setKnowledgePiTemplate(_ edit: LayerEditor.FileEdit, base: KnowledgeBase?) async throws {
        defer { Task { await refresh() } }
        try await oneLayerEditAtATime { brain in try await KnowledgePiTemplate.apply(edit, base: base, brain: brain, env: .current) }
    }

    /// Import to Brain… of an instruction section: the layer's AGENTS.md text (committed), then the
    /// file when asked; in line with the other layer edits.
    func applyInstructionImport(_ plan: InstructionImport.Plan) async throws {
        defer { Task { await refresh() } }
        try await oneLayerEditAtATime { brain in try await InstructionImport.apply(plan, brain: brain, env: .current) }
    }

    /// The home record's context for a partial home render (Move to Global…).
    private func homeContext() -> SkillMove.Context {
        let env = HarnessEnvironment.current
        return SkillMove.Context(env: env, store: projectStore, homeID: ProjectRecords.homeID(machineName: machine.homeName),
                                 installed: skills, targets: installedTargets, projectFolders: brainProjectFolders,
                                 piAgentDirSetting: env.variables["PI_CODING_AGENT_DIR"], rememberPiAgentDir: true)
    }

    /// Move to Global…, step 1: the section joins core (committed, in line with the other layer
    /// edits); returns step 2's preview of the global files' core blocks.
    func commitInstructionMoveToGlobal(_ plan: InstructionMove.GlobalPlan, project: URL?) async throws -> InstructionMove.Blocks {
        let context = homeContext()
        var root: URL?
        try await oneLayerEditAtATime { brain in
            try await InstructionMove.commit(plan, brain: brain, env: context.env)
            root = brain.root
        }
        guard let root else { throw Self.noBrain }
        return await Task.detached { InstructionMove.blocks(for: plan, project: project, context: context, brainRoot: root) }.value
    }

    /// Move to Global…, step 2: the core blocks, then (when asked and safe) the file's removal;
    /// holding the home folder's worktree sync.
    func finishInstructionMoveToGlobal(_ plan: InstructionMove.GlobalPlan, blocks: InstructionMove.Blocks, removeSource: Bool,
                                       project: URL?) async throws {
        defer { Task { await refresh() } }
        let context = homeContext()
        try await holdingWorktrees(all: [context.homeID]) {
            try await InstructionMove.finish(plan, blocks: blocks, removeSource: removeSource, project: project, context: context)
        }
    }

    /// Global Instructions in Brain: the core text and its copies in the global files. Off the main thread.
    /// The login shell's variables, read once per run: the folder variables AKit.app doesn't see.
    private var shellVariables: [String: String]?

    /// Global Instructions → Loaded in Sessions. The shell's variables are read once; the app's
    /// session list is reused unless the shell moves a harness's folder.
    func instructionSightings() async -> GlobalInstructions.Sightings {
        let env = HarnessEnvironment.current
        if shellVariables == nil { shellVariables = await LoginShell.variables(in: env).values }
        let shell = shellVariables, sessions = sessions.isEmpty ? nil : sessions
        return await Task.detached { GlobalInstructions.sightings(env: env, shell: shell, sessions: sessions) }.value
    }

    func globalInstructionsStatus() async -> GlobalInstructions.Status? {
        guard let brain else { return nil }
        let context = homeContext()
        return await Task.detached { GlobalInstructions.status(context: context, brain: brain) }.value
    }

    /// Global Instructions → Edit…, step 1: the new core text (a commit, in line with the other
    /// layer edits); returns step 2's preview of the global files' blocks.
    func commitGlobalInstructions(_ plan: GlobalInstructions.EditPlan) async throws -> GlobalInstructions.HomeBlocks {
        let context = homeContext()
        var root: URL?
        try await oneLayerEditAtATime { brain in
            try await GlobalInstructions.commit(plan, brain: brain, env: context.env)
            root = brain.root
        }
        guard let root else { throw Self.noBrain }
        await refresh()
        return await Task.detached { GlobalInstructions.homeBlocks(context: context, brainRoot: root) }.value
    }

    /// The core blocks of the global files as the brain has them now (Update Blocks…).
    func globalInstructionBlocks() async -> GlobalInstructions.HomeBlocks? {
        guard let root = brain?.root else { return nil }
        let context = homeContext()
        return await Task.detached { GlobalInstructions.homeBlocks(context: context, brainRoot: root) }.value
    }

    /// Step 2: the blocks are written, holding the home folder's worktree sync.
    func applyGlobalInstructionBlocks(_ blocks: GlobalInstructions.HomeBlocks) async throws {
        defer { Task { await refresh() } }
        let context = homeContext()
        try await holdingWorktrees(all: [context.homeID]) {
            try await GlobalInstructions.applyHome(blocks, context: context)
        }
    }

    /// Take Over…, step 1: the picked own text joins core (one commit); returns the blocks' preview.
    func commitGlobalTakeOver(_ plan: GlobalInstructions.TakeOverPlan) async throws -> GlobalInstructions.HomeBlocks {
        let context = homeContext()
        var root: URL?
        try await oneLayerEditAtATime { brain in
            try await GlobalInstructions.commit(plan, brain: brain, env: context.env)
            root = brain.root
        }
        guard let root else { throw Self.noBrain }
        await refresh()
        return await Task.detached { GlobalInstructions.homeBlocks(context: context, brainRoot: root) }.value
    }

    /// Take Over…, step 2: the blocks (when any changed), then the picked text leaves the files
    /// whose block has it. Returns what stayed and why.
    func finishGlobalTakeOver(_ plan: GlobalInstructions.TakeOverPlan, blocks: GlobalInstructions.HomeBlocks) async throws -> [String] {
        defer { Task { await refresh() } }
        let context = homeContext()
        return try await holdingWorktrees(all: [context.homeID]) {
            if blocks.canApply { try await GlobalInstructions.applyHome(blocks, context: context) }
            let env = context.env
            return await Task.detached { GlobalInstructions.removeTakenOver(plan, env: env) }.value
        }
    }

    /// Global Instructions → Analyze: one part over this Mac's global files, saved with the
    /// other parts' findings. Review and Sessions call `agent` (send policy, scrub, limit, send log).
    func analyzeGlobalInstructions(_ part: InstructionAnalysis.Part, agent: LabAgent?) async throws -> InstructionAnalysis.Report {
        let env = HarnessEnvironment.current
        let installed = Set(installations.map(\.id))
        let harnesses = InstructionScanner.harnesses.filter(installed.contains)
        let projects = Array(brainProjectFolders.values)
        let inventory = InstructionAnalysis.Inventory(skills: Array(Set(skills.map(\.name))), mcpServers: Array(Set(mcpServers.map(\.name))),
                                                      harnesses: harnesses.map(\.displayName))
        return try await Cancellation.followingTask {
            try await InstructionAnalysis.run(part, harnesses: harnesses, projects: projects, inventory: inventory, agent: agent, env: env)
        }
    }

    /// Rewrite with Skill…: one model call through `agent`'s harness and its own sign-in, with the
    /// chosen model and effort (send policy, scrub,
    /// limit, send log) rewrites the file by the skill's guidance; returns the change as a plan
    /// to show and apply. `reader`: the harness that reads the file on the screen, the data's
    /// origin for the send policy. A file the scrub would change is not sent: the masked text
    /// would come back and be written over the real value. Cancelling the calling task stops
    /// the account check and the call: their processes run in a scope that follows the task.
    func rewriteInstruction(_ file: URL, skill: Skill, request: String, agent: LabAgent, reader: HarnessID,
                            rendered: Set<String>) async throws -> InstructionEdit.Plan {
        let env = HarnessEnvironment.current
        let origin: SendOrigin
        switch reader {
        case .claudeCode: origin = .code(.claudeCode)
        case .pi: origin = .code(.pi)
        default:
            throw InstructionRewrite.Failure(message: "Rewrite with Skill works on files Claude Code or Pi read: switch the screen to one of them.")
        }
        guard let original = try? Data(contentsOf: file), let text = String(data: original, encoding: .utf8) else {
            throw InstructionRewrite.Failure(message: "\(file.tildePath) can't be read as text.")
        }
        guard let skillText = try? String(contentsOf: skill.realFile, encoding: .utf8) else {
            throw InstructionRewrite.Failure(message: "\(skill.realFile.tildePath) can't be read, so the skill gives no guidance. Pick another skill.")
        }
        let prepared = try InstructionRewrite.prepare(file: text, skillName: skill.name, skill: skillText, request: request)
        let answer = try await Cancellation.followingTask {
            try await rewriteCall(prepared, agent: agent, origin: origin, env: env)
        }
        let rewritten = try InstructionRewrite.result(answer.text, prepared: prepared)
        return try InstructionEdit.editing(file, original: original, to: rewritten, rendered: rendered, env: env)
    }

    /// The gate, the scrub check and the call of Rewrite with Skill.
    private nonisolated func rewriteCall(_ prepared: InstructionRewrite.Prepared, agent: LabAgent, origin: SendOrigin,
                                         env: HarnessEnvironment) async throws -> ModelCall.Answer {
        let gate = try await SendGate.open(agent: agent, env: env)
        let checks = [gate.scrub(prepared.input), gate.scrub(prepared.system)]
        if checks[0].text != prepared.input || checks[1].text != prepared.system {
            var counts: [String: Int] = [:]
            for check in checks { counts.merge(check.counts, uniquingKeysWith: +) }
            let found = counts.sorted { $0.key < $1.key }.map { "\($0.key) ×\($0.value)" }.joined(separator: ", ")
            throw InstructionRewrite.Failure(message: "The send scrub would mask parts of the file or the skill (\(found)), and the answer would bring the masked text back. AKit doesn't send it: edit those lines by hand, or change the scrub rules in Settings.")
        }
        let folder = FileManager.default.temporaryDirectory.appending(path: "akit-rewrite-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        return try await ModelCall.run(
            ModelCall.Request(agent: agent, purpose: "instruction rewrite", system: prepared.system, input: prepared.input,
                              schema: InstructionRewrite.schema, origin: origin),
            gate: gate, folder: folder, env: env)
    }

    private var lastLayerEdit: Task<Void, Never>?

    /// Runs layer edits one after another: two edits of one layer.yaml (or two git commits)
    /// at the same time could lose a change.
    private func oneLayerEditAtATime(_ edit: @escaping @MainActor (Brain) async throws -> Void) async throws {
        let previous = lastLayerEdit
        let task = Task { @MainActor in
            await previous?.value
            guard let brain else { throw Self.noBrain }
            try await edit(brain)
        }
        lastLayerEdit = Task { _ = try? await task.value }
        try await task.value
    }

    /// The brain against its git remote; nil when it isn't a git repo.
    private(set) var brainSync: BrainSync.Status?
    private(set) var isSyncingBrain = false
    /// Bumped by every sync, so a fetch that started earlier can't overwrite its result.
    private var brainSyncGeneration = 0
    private var brainFetch: Task<Void, Never>?

    /// Asks the remote what's new (network), then updates `brainSync`.
    func fetchBrainSync() async {
        guard brain != nil, !isSyncingBrain else { return }
        let root = brainRoot, generation = brainSyncGeneration
        let task = Task {
            let status = await BrainSync.status(of: root, env: .current, fetch: true)
            if !Task.isCancelled, !isSyncingBrain, generation == brainSyncGeneration, root == brainRoot { brainSync = status }
        }
        brainFetch = task
        await task.value
    }

    /// Publishes this Mac's usage summaries, pulls the other Macs' commits and pushes this one's
    /// (`InsightsSync`, as `akit sync`), then rescans.
    /// First the text copy of the bases and meetings (`BrainBackup`); its lines come back too.
    func syncBrain() async throws -> (backup: [String], sync: InsightsSync.Outcome) {
        guard let brain else { throw Self.noBrain }
        guard !isSyncingBrain else {
            throw NSError(domain: "AKit", code: 5, userInfo: [NSLocalizedDescriptionKey: "The brain is already syncing."])
        }
        isSyncingBrain = true
        brainSyncGeneration += 1
        // Let a running fetch finish first: two fetches at once can fail on git's ref locks.
        brainFetch?.cancel()
        await brainFetch?.value
        let root = brainRoot
        defer { Task { await refresh() } }
        do {
            // Off the main thread: the host name can take a network lookup.
            let projectsRoot = projectsRoot
            let outcome = try await Task.detached {
                let backup = await BrainBackup.run(env: .current, brain: brain.root)
                return (backup.lines, try await InsightsSync.run(env: .current, brain: brain, projectsRoot: projectsRoot))
            }.value
            brainSync = await BrainSync.status(of: root, env: .current, fetch: false)
            isSyncingBrain = false
            return (backup: outcome.0, sync: outcome.1)
        } catch {
            brainSync = await BrainSync.status(of: root, env: .current, fetch: false)
            isSyncingBrain = false
            throw error
        }
    }

    private static let noBrain = NSError(domain: "AKit", code: 4, userInfo: [NSLocalizedDescriptionKey: "The brain is not loaded."])

    // MARK: Corrections

    /// Insights → Corrections → Apply…: the rule into Global Instructions (a brain commit, in line
    /// with the other layer edits, then the global files, holding the home folder's worktree sync)
    /// or a project's file. Returns lines of what was written.
    func applyCorrectionRule(_ plan: CorrectionRules.Plan, pattern: CorrectionPattern) async throws -> [String] {
        defer { Task { await refresh() } }
        let context = homeContext()
        guard plan.target == .global else {
            return try await CorrectionRules.apply(plan, pattern: pattern, brain: nil, context: nil, env: context.env)
        }
        var lines: [String] = []
        try await oneLayerEditAtATime { brain in
            lines = try await self.holdingWorktrees(all: [context.homeID]) {
                try await CorrectionRules.apply(plan, pattern: pattern, brain: brain, context: context, env: context.env)
            }
        }
        return lines
    }

    /// Remove Rule…: the same ways back out.
    func removeCorrectionRule(_ plan: CorrectionRules.Plan) async throws -> [String] {
        defer { Task { await refresh() } }
        let context = homeContext()
        guard plan.target == .global else {
            return try await CorrectionRules.remove(plan, brain: nil, context: nil, env: context.env)
        }
        var lines: [String] = []
        try await oneLayerEditAtATime { brain in
            lines = try await self.holdingWorktrees(all: [context.homeID]) {
                try await CorrectionRules.remove(plan, brain: brain, context: context, env: context.env)
            }
        }
        return lines
    }

    // MARK: Project setup

    /// Render targets for the harnesses installed on this Mac (`claude`, `pi`, …).
    var installedTargets: [String] {
        installations.compactMap { ProjectAnswers.target(for: $0.id) }
    }

    /// The brain's id for a project folder (from its git remote).
    func projectID(for project: URL) async -> String {
        await ProjectRecords.projectID(for: project, projectsRoot: projectsRoot, env: .current)
    }

    /// The first projects folder: project ids of folders without a git remote are relative to it
    /// (the `akit` command reads the same setting).
    var projectsRoot: URL {
        let env = HarnessEnvironment.current
        return projectRoots.first.map(env.expand) ?? env.homeDirectory.appending(path: "Projects")
    }

    /// Brain project ids found on this Mac → their folders: the home folder and every known project.
    /// A project's main checkout wins over its git worktrees, which share its id.
    func projectFolders(of projects: [URL]? = nil) async -> [String: URL] {
        let env = HarnessEnvironment.current, projects = projects ?? self.projects
        var found: [String: [URL]] = [:]
        await withTaskGroup(of: (String, URL).self) { group in
            for project in projects {
                group.addTask { (await self.projectID(for: project), project) }
            }
            for await (id, folder) in group { found[id, default: []].append(folder) }
        }
        var folders = found.compactMapValues { GitCheckout.preferred($0) }
        folders[ProjectRecords.homeID(machineName: machine.homeName)] = env.homeDirectory
        return folders
    }

    /// What rendering these answers would change in the project (or the home folder). Only reads.
    func projectPlan(project: URL, id: String, answers: ProjectAnswers, forHome: Bool = false) async -> ProjectSetup.Plan? {
        guard let brain else { return nil }
        let store = projectStore
        let piSetting = HarnessEnvironment.current.variables["PI_CODING_AGENT_DIR"]
        return await Task.detached {
            ProjectSetup.plan(project: project, id: id, answers: answers, brain: brain, store: store, forHome: forHome, piAgentDirSetting: piSetting,
                              rememberPiAgentDir: true)
        }.value
    }

    /// What forgetting a project would trash; nil when nothing is saved for it. Only reads.
    func forgetPreview(id: String, folder: URL?, forHome: Bool) async -> ProjectForget.Preview? {
        guard let brain else { return nil }
        let store = projectStore
        let piSetting = HarnessEnvironment.current.variables["PI_CODING_AGENT_DIR"]
        return await Task.detached {
            ProjectForget.preview(id: id, folder: folder, forHome: forHome, brain: brain, store: store, piAgentDirSetting: piSetting,
                                  rememberPiAgentDir: true)
        }.value
    }

    /// Trashes the files AKit wrote in the project (unless `keepFiles`) and its record, then rescans.
    func forget(_ preview: ProjectForget.Preview, keepFiles: Bool) async throws {
        guard let brain else {
            throw NSError(domain: "AKit", code: 4, userInfo: [NSLocalizedDescriptionKey: "The brain is not loaded; open the Brain screen again."])
        }
        defer { Task { await refresh() } }
        let env = HarnessEnvironment.current
        try await holdingWorktrees(preview.id) {
            try await ProjectForget.run(preview, keepFiles: keepFiles, brain: brain, home: env.homeDirectory, env: env)
        }
    }

    /// Writes the project files (backup first), saves answers in the plan's store, then rescans.
    func applyProject(_ plan: ProjectSetup.Plan, excluding: Set<String>, accepting: Set<String> = []) async throws -> ProjectSetup.Outcome {
        guard let brain else {
            throw NSError(domain: "AKit", code: 4, userInfo: [NSLocalizedDescriptionKey: "The brain is not loaded; open the Brain screen again."])
        }
        defer { Task { await refresh() } }
        let env = HarnessEnvironment.current
        return try await holdingWorktrees(plan.id) {
            try await ProjectSetup.apply(plan, excluding: excluding, accepting: accepting, brain: brain, home: env.homeDirectory, env: env)
        }
    }

    // MARK: Move to Project

    /// One skill's calls per project over the last 30 days (`akit stats skill`), from the index as
    /// it is: opened read-only, never imported or migrated; nil without one. Only reads.
    func skillCalls(_ name: String) async -> SkillCallsReport? {
        let env = HarnessEnvironment.current, brain = brain
        return await Task.detached {
            guard let database = IndexSchema.openReadOnly(InsightsPaths(env: env).database) else { return nil }
            return try? SkillCalls.report(database, skill: name, brain: brain, env: env, hardware: MachineProfile.currentHardwareHash())
        }.value
    }

    /// What moving the skill into these projects would do (`SkillMove.plan`). Only reads.
    func moveSkillPlan(name: String, targets: [SkillMove.Target], mode: LayerSkill.Mode, keepGlobal: Bool) async -> SkillMove.Plan? {
        guard let brain else { return nil }
        let env = HarnessEnvironment.current
        let context = SkillMove.Context(env: env, store: projectStore, homeID: ProjectRecords.homeID(machineName: machine.homeName),
                                        installed: skills, targets: installedTargets, projectFolders: brainProjectFolders,
                                        piAgentDirSetting: env.variables["PI_CODING_AGENT_DIR"], rememberPiAgentDir: true)
        return await Task.detached {
            SkillMove.plan(name: name, targets: targets, mode: mode, keepGlobal: keepGlobal, brain: brain, context: context)
        }.value
    }

    /// Moves the skill (brain, projects, core, home folder), holding the worktree sync of every
    /// project it writes, then rescans. A `SkillMove.Failure` carries what was done before it stopped.
    func moveSkill(_ plan: SkillMove.Plan) async throws -> SkillMove.Outcome {
        guard let brain else {
            throw NSError(domain: "AKit", code: 4, userInfo: [NSLocalizedDescriptionKey: "The brain is not loaded; open the Brain screen again."])
        }
        defer { Task { await refresh() } }
        let env = HarnessEnvironment.current
        let ids = Set(plan.adding.map(\.id) + (plan.home.map { [$0.id] } ?? []))
        return try await holdingWorktrees(all: ids) {
            try await SkillMove.apply(plan, brain: brain, env: env)
        }
    }

    // MARK: Move to Global

    /// What moving the skill from these projects into the core layer would do
    /// (`SkillMove.planToGlobal`); `from` nil: every project whose answers list it. Only reads.
    func moveToGlobalPlan(name: String, from: [String]?, mode: LayerSkill.Mode?) async -> SkillMove.GlobalPlan? {
        guard let brain else { return nil }
        let env = HarnessEnvironment.current
        let context = SkillMove.Context(env: env, store: projectStore, homeID: ProjectRecords.homeID(machineName: machine.homeName),
                                        installed: skills, targets: installedTargets, projectFolders: brainProjectFolders,
                                        piAgentDirSetting: env.variables["PI_CODING_AGENT_DIR"], rememberPiAgentDir: true)
        return await Task.detached { SkillMove.planToGlobal(name: name, from: from, mode: mode, brain: brain, context: context) }.value
    }

    /// Moves it (brain, core, home folder, then the projects), holding the worktree sync of every
    /// folder it writes, then rescans. A `SkillMove.GlobalFailure` says where the skill is.
    func moveToGlobal(_ plan: SkillMove.GlobalPlan) async throws -> SkillMove.GlobalOutcome {
        guard let brain else {
            throw NSError(domain: "AKit", code: 4, userInfo: [NSLocalizedDescriptionKey: "The brain is not loaded; open the Brain screen again."])
        }
        defer { Task { await refresh() } }
        let env = HarnessEnvironment.current
        return try await holdingWorktrees(all: Set(plan.holds)) {
            try await SkillMove.applyToGlobal(plan, brain: brain, env: env)
        }
    }

    // MARK: Remove Everywhere

    /// Every place the harnesses load the skill from and what removing it does
    /// (`SkillRemoval.plan`); `leaving`: unticked places, nil for the defaults. Only reads.
    func removalPlan(name: String, leaving: Set<String>?) async -> SkillRemoval.Plan {
        let env = HarnessEnvironment.current, brain = brain
        let context = SkillMove.Context(env: env, store: projectStore, homeID: ProjectRecords.homeID(machineName: machine.homeName),
                                        installed: skills, targets: installedTargets, projectFolders: brainProjectFolders,
                                        piAgentDirSetting: env.variables["PI_CODING_AGENT_DIR"], rememberPiAgentDir: true)
        return await Task.detached { SkillRemoval.plan(name: name, brain: brain, context: context, leaving: leaving) }.value
    }

    /// Removes the ticked places, holding the worktree sync of every project it writes, then
    /// rescans (the Insights tables load again). A `SkillRemoval.Failure` says what was done.
    func removeEverywhere(_ plan: SkillRemoval.Plan) async throws -> SkillRemoval.Outcome {
        defer { Task { await refresh() } }
        let env = HarnessEnvironment.current, brain = brain
        return try await holdingWorktrees(all: Set(plan.projects)) {
            try await SkillRemoval.apply(plan, brain: brain, env: env)
        }
    }

    /// Disable Plugin…: what turning the plugin off changes, and which skills go with it. Only reads.
    func pluginPlan(_ plugin: String) throws -> PluginSwitch.Plan {
        let servers = mcpServers.filter { if case .plugin(let name) = $0.scope { name == plugin } else { false } }.map(\.name)
        return try PluginSwitch.plan(plugin: plugin, installed: skills, servers: servers, projects: Array(brainProjectFolders.values),
                                     in: .current)
    }

    /// Turns the plugin off in Claude Code's settings (backup first), then rescans.
    func disablePlugin(_ plan: PluginSwitch.Plan) async throws {
        let home = HarnessEnvironment.current.homeDirectory
        _ = try await Task.detached { try PluginSwitch.apply(plan, home: home) }.value
        await refresh()
    }

    // MARK: Worktrees

    /// What a worktree sync of a local-only project did, and when.
    struct WorktreeSync {
        let outcome: ProjectWorktrees.Outcome
        let date: Date
    }

    /// The last worktree sync of each local-only project that changed something or found
    /// something new, by project id: on refresh, about a second after a worktree is added or
    /// removed, or from Sync Worktrees.
    private(set) var worktreeSyncs: [String: WorktreeSync] = [:]
    /// Projects whose worktrees are being synced now, or that an Apply or Forget is changing.
    private(set) var worktreesSyncing: Set<String> = []
    /// A sync was asked for while one ran: run once more when it ends.
    @ObservationIgnored private var worktreesSyncAgain: Set<String> = []
    /// Set-up local-only projects on this Mac (main checkouts), by id, from the last scan.
    @ObservationIgnored private var localOnlyFolders: [String: URL] = [:]
    @ObservationIgnored private var worktreeWatcher: WorktreeWatcher?

    /// The project's worktrees and what each lacks; nil when the folder is not the top of a main
    /// checkout or AKit's block is broken. Only reads.
    func worktreeStatus(of folder: URL) async -> ProjectWorktrees.Status? {
        await Task.detached { ProjectWorktrees.status(of: folder, env: .current) }.value
    }

    /// Links AKit's files into the project's worktrees and removes its stale links (layers.md:
    /// these writes need no preview). The outcome lands in `worktreeSyncs`.
    func syncWorktrees(id: String, folder: URL) async {
        guard !worktreesSyncing.contains(id) else {
            worktreesSyncAgain.insert(id)
            return
        }
        worktreesSyncing.insert(id)
        defer { worktreesSyncing.remove(id) }
        repeat {
            worktreesSyncAgain.remove(id)
            let outcome = await Task.detached { ProjectWorktrees.sync(folder, env: .current) }.value
            await syncMCPWorktrees(only: folder)
            // The same result again changes nothing on screen, so the page doesn't reload.
            if let last = worktreeSyncs[id]?.outcome, !outcome.changed, outcome.problems == last.problems,
               outcome.conflicts == last.conflicts, outcome.worktrees == last.worktrees { continue }
            worktreeSyncs[id] = WorktreeSync(outcome: outcome, date: .now)
        } while worktreesSyncAgain.contains(id)
    }

    /// Runs an Apply or Forget, which sync the project's worktrees themselves, with the project
    /// held in the same gate as `syncWorktrees`: a running sync ends first, and syncs asked for
    /// meanwhile wait and run once after.
    private func holdingWorktrees<T>(_ id: String, _ work: () async throws -> T) async throws -> T {
        try await holdingWorktrees(all: [id], work)
    }

    /// The same for several projects at once (Move to Project applies to each of them).
    private func holdingWorktrees<T>(all ids: Set<String>, _ work: () async throws -> T) async throws -> T {
        while !worktreesSyncing.isDisjoint(with: ids) { try? await Task.sleep(for: .milliseconds(100)) }
        worktreesSyncing.formUnion(ids)
        defer {
            worktreesSyncing.subtract(ids)
            for id in ids where worktreesSyncAgain.remove(id) != nil { worktreesChanged(id) }
        }
        return try await work()
    }

    /// After a scan: watch the worktrees of every set-up local-only project on this Mac and sync
    /// them, quietly. Snapshots change no files, so they skip it.
    private func followLocalOnlyWorktrees() {
        guard DebugSnapshot.options == nil else { return }
        let store = projectStore
        var folders: [String: URL] = [:], commonDirs: [String: URL] = [:]
        for project in brain?.projects ?? [] where !project.isHome && project.answers.isLocalOnly(store: store) {
            guard let folder = brainProjectFolders[project.id], let checkout = brainProjectCheckouts[project.id], !checkout.isLinkedWorktree else { continue }
            folders[project.id] = folder
            commonDirs[project.id] = checkout.commonDir
        }
        localOnlyFolders = folders
        if worktreeWatcher == nil, !commonDirs.isEmpty {
            worktreeWatcher = WorktreeWatcher { [weak self] id in self?.worktreesChanged(id) }
        }
        worktreeWatcher?.watch(commonDirs)
        Task {
            for (id, folder) in folders { await syncWorktrees(id: id, folder: folder) }
        }
    }

    /// A worktree of the project came or went: sync only that project, not a full refresh.
    private func worktreesChanged(_ id: String) {
        guard let folder = localOnlyFolders[id] else { return }
        Task { await syncWorktrees(id: id, folder: folder) }
    }

    // MARK: Diagnostics

    /// Collecting diagnostics, or they were just copied (Help → Copy Diagnostics).
    private(set) var diagnosticsNotice: String?

    /// `akit doctor`'s report with this app's settings and its view of the projects. Only reads.
    func diagnostics() async -> String {
        diagnosticsNotice = "Collecting diagnostics…"
        let env = HarnessEnvironment.current
        let brainRoot = brainRoot, roots = projectRoots.map(env.expand), app = Bundle.main.bundleURL
        let folders = brainProjectFolders.isEmpty ? nil : brainProjectFolders
        return await Task.detached {
            await Doctor.report(Doctor.Input(env: env, brainRoot: brainRoot, projectRoots: roots, appBundle: app,
                                             projectFolders: folders))
        }.value
    }

    /// Shows a short note for a few seconds (after the report is on the pasteboard).
    func showDiagnosticsNotice(_ text: String) {
        diagnosticsNotice = text
        Task {
            try? await Task.sleep(for: .seconds(3))
            if diagnosticsNotice == text { diagnosticsNotice = nil }
        }
    }

    /// Harnesses described by the user in `~/.akit/harnesses.json`.
    private(set) var customHarnesses: [CustomHarness] = []
    /// Set when `~/.akit/harnesses.json` can't be read; AKit then refuses to overwrite it.
    private(set) var customHarnessError: String?

    var checkedAdapters: [String] { HarnessCatalog.adapters.map(\.displayName) + customHarnesses.map(\.name) }
    var builtInNames: [String] { HarnessCatalog.adapters.map(\.displayName) }

    /// Where these settings were kept before `config.json`; the command reads them while the
    /// config lacks them, for one release.
    private static let projectRootsKey = "projectRoots"
    private static let brainPathKey = "brainPath"
    static let defaultBrainPath = Brain.defaultPath
    /// Config writes in order, off the main actor (`AKitConfig.update` may wait for its lock).
    private static let configQueue = DispatchQueue(label: "dev.ussov.akit.config")
    /// A refresh was requested while a scan was running: scan once more when it ends.
    private var rescanRequested = false

    init() {
        let defaults = UserDefaults.standard
        let oldRoots = defaults.stringArray(forKey: Self.projectRootsKey), oldBrain = defaults.string(forKey: Self.brainPathKey)
        var config = AKitConfig(), loadError: String?
        do {
            config = try AKitConfig.load(env: .current)
        } catch {
            loadError = error.localizedDescription
        }
        // Demo screenshots run in a made-up home: this Mac's saved folders don't belong in them.
        projectRoots = DebugSnapshot.options?.demo == true ? ProjectFinder.defaultRoots
            : config.projectRoots.flatMap { $0.isEmpty ? nil : $0 } ?? oldRoots ?? ProjectFinder.defaultRoots
        brainPath = DebugSnapshot.options?.brain ?? config.brain ?? oldBrain ?? Self.defaultBrainPath
        configError = loadError
        // Once: what UserDefaults kept before config.json moves into it.
        if loadError == nil, (config.projectRoots == nil && oldRoots != nil) || (config.brain == nil && oldBrain != nil) {
            let roots = oldRoots.flatMap { $0.isEmpty || $0 == ProjectFinder.defaultRoots ? nil : $0 }
            let brain = oldBrain.flatMap { $0 == Self.defaultBrainPath ? nil : $0 }
            saveConfig { config in
                config.projectRoots = config.projectRoots ?? roots
                config.brain = config.brain ?? brain
            }
        }
    }

    /// Writes a change of `~/.akit/config.json`; then the old UserDefaults keys go, so the command
    /// never falls back to a stale one. Snapshots never write this Mac's settings.
    private func saveConfig(_ change: @escaping @Sendable (inout AKitConfig) -> Void) {
        guard DebugSnapshot.options == nil else { return }
        configWrites += 1
        let env = HarnessEnvironment.current, oldKeys = [Self.projectRootsKey, Self.brainPathKey]
        Self.configQueue.async {
            var failure: String?
            do {
                try AKitConfig.update(env: env, change)
                for key in oldKeys { UserDefaults.standard.removeObject(forKey: key) }
            } catch {
                failure = error.localizedDescription
            }
            Task { @MainActor [weak self] in self?.configError = failure }
        }
    }

    /// Starts watching what the scan reads, again when the brain moves. Snapshots never watch.
    func watchSetup() {
        guard DebugSnapshot.options == nil else { return }
        let watch = SetupWatch(env: .current, brain: brainRoot)
        guard setupWatcher?.watch != watch else { return }
        setupWatcher = SetupWatcher(watch: watch) { [weak self] in
            Task { await self?.followDisk() }
        }
    }

    /// Follows a change made outside the app (an agent's `akit config`, `akit apply`, a harness
    /// setting): the config's brain and project folders, then a rescan.
    func followDisk() async {
        let env = HarnessEnvironment.current, written = configWrites
        // Queued after this app's own writes, so it never reads a value about to be replaced.
        let loaded: Result<AKitConfig, any Error> = await withCheckedContinuation { done in
            Self.configQueue.async { done.resume(returning: Result { try AKitConfig.load(env: env) }) }
        }
        if written == configWrites {
            switch loaded {
            case .success(let config):
                configError = nil
                let defaults = UserDefaults.standard
                let roots = config.projectRoots.flatMap { $0.isEmpty ? nil : $0 }
                    ?? defaults.stringArray(forKey: Self.projectRootsKey) ?? ProjectFinder.defaultRoots
                if roots != projectRoots { projectRoots = roots }
                let brain = config.brain ?? defaults.string(forKey: Self.brainPathKey) ?? Self.defaultBrainPath
                if brain != brainPath { brainPath = brain }
            case .failure(let error):
                configError = error.localizedDescription
            }
        }
        await refresh()
    }

    /// Re-detect harnesses, their versions and skills. Files are only read.
    func refresh() async {
        guard !isScanning else {
            rescanRequested = true
            return
        }
        isScanning = true
        machine = MachineProfile.load(home: HarnessEnvironment.current.homeDirectory)
        repeat {
            rescanRequested = false
            await scan()
        } while rescanRequested
        isScanning = false
    }

    /// Moves a skill to the Trash, then rescans.
    func delete(_ skill: Skill) async throws {
        _ = try await Task.detached {
            // Resolve before trashing: afterwards the path no longer exists.
            let folder = skill.realFolder.resolvingSymlinksInPath()
            try SkillRemover.moveToTrash(skill)
            InstalledSkillLock.forget(folder: folder, in: .current)
        }.value
        await refresh()
    }

    /// Plans a skill switch change and opens its sheet (or the alert, when it can't be done).
    func requestSkillSwitch(_ skill: Skill, harness: HarnessID, to state: SkillSwitchState) {
        do {
            let plan = try SkillSwitches.plan(skill, harness: harness, to: state, in: .current)
            guard !plan.changesNothing else { return }
            skillSwitchRequest = SkillSwitchRequest(plan: plan)
        } catch {
            skillSwitchError = error.message
        }
    }

    /// Writes a planned switch change (backup first; refused if the file changed), then rescans.
    func applySkillSwitch(_ plan: SkillSwitches.Plan) async throws -> URL? {
        let home = HarnessEnvironment.current.homeDirectory
        let backup = try await Task.detached { try SkillSwitches.apply(plan, home: home) }.value
        await refresh()
        return backup
    }

    /// Plans making the skill Manual or Auto (`SkillInvocation.plan`, only reads) and opens its
    /// sheet, or the alert when it can't be done.
    func requestSkillInvocation(_ skill: Skill, manual: Bool) {
        let env = HarnessEnvironment.current, brain = brain, link = brainLinks[skill.id]
        let context = SkillMove.Context(env: env, store: projectStore, homeID: ProjectRecords.homeID(machineName: machine.homeName),
                                        installed: skills, targets: installedTargets, projectFolders: brainProjectFolders,
                                        piAgentDirSetting: env.variables["PI_CODING_AGENT_DIR"], rememberPiAgentDir: true)
        Task {
            let result = await Task.detached {
                Result { try SkillInvocation.plan(skill, link: link, manual: manual, brain: brain, context: context) }
            }.value
            switch result {
            case .success(let plan):
                if plan.changesNothing {
                    skillInvocationError = "\(plan.skill) is already \(manual ? "Manual" : "Auto"); there is nothing to change."
                } else {
                    skillInvocationRequest = SkillInvocationRequest(plan: plan)
                }
            case .failure(let error): skillInvocationError = error.localizedDescription
            }
        }
    }

    /// Plans making every global skill Manual or Auto (`SkillInvocation.planAll`, only reads) and
    /// opens its sheet, or the alert when nothing would change.
    func requestGlobalInvocation(manual: Bool) {
        let env = HarnessEnvironment.current, brain = brain, links = brainLinks
        let candidates = SkillInvocation.globalCandidates(skills, manual: manual)
        guard !candidates.isEmpty else {
            skillInvocationError = "Every global skill is already \(SkillInvocationText.title(manual: manual)); there is nothing to change."
            return
        }
        let context = SkillMove.Context(env: env, store: projectStore, homeID: ProjectRecords.homeID(machineName: machine.homeName),
                                        installed: skills, targets: installedTargets, projectFolders: brainProjectFolders,
                                        piAgentDirSetting: env.variables["PI_CODING_AGENT_DIR"], rememberPiAgentDir: true)
        Task {
            let plan = await Task.detached {
                SkillInvocation.planAll(candidates, links: links, manual: manual, brain: brain, context: context)
            }.value
            globalInvocationRequest = GlobalInvocationRequest(plan: plan)
        }
    }

    /// Carries out the planned change of many skills, then rescans. With rendered copies: in line
    /// with the Brain screen's layer edits, holding the home folder's worktree sync.
    func applyGlobalInvocation(_ plan: SkillInvocation.BulkPlan) async throws {
        defer { Task { await refresh() } }
        let env = HarnessEnvironment.current
        guard !plan.holds.isEmpty || !plan.layers.isEmpty else {
            _ = try await SkillInvocation.applyAll(plan, brain: brain, env: env)
            return
        }
        try await oneLayerEditAtATime { [self] brain in
            _ = try await holdingWorktrees(all: Set(plan.holds)) {
                try await SkillInvocation.applyAll(plan, brain: brain, env: env)
            }
        }
    }

    /// Carries out a planned model invocation change (backup first; refused if a file changed),
    /// then rescans. A rendered copy: one layer edit at a time, holding the home folder's worktree sync.
    func applySkillInvocation(_ plan: SkillInvocation.Plan) async throws {
        defer { Task { await refresh() } }
        let env = HarnessEnvironment.current
        guard plan.layer != nil else {
            _ = try await SkillInvocation.apply(plan, brain: brain, env: env)
            return
        }
        // A layer's mode changes: in line with the Brain screen's layer edits.
        try await oneLayerEditAtATime { [self] brain in
            _ = try await holdingWorktrees(all: Set(plan.holds)) {
                try await SkillInvocation.apply(plan, brain: brain, env: env)
            }
        }
    }

    /// The installed skill a name from session records stands for: Claude Code's command name
    /// (the folder, `anthropic-skills:<folder>` for claude.ai skills), Insights' `plugin:name` for a
    /// plugin skill, else the SKILL.md name (Pi). The personal one first, then a project's.
    func installedSkill(named name: String) -> Skill? {
        func names(_ skill: Skill) -> [String] {
            if case .plugin(let plugin) = skill.scope { return ["\(plugin):\(skill.name)"] }
            return [SkillSwitches.claudeName(of: skill), skill.name].compactMap { $0 }
        }
        let sorted = skills.sorted { $0.scope.sortRank < $1.scope.sortRank }
        return sorted.first { names($0).first == name } ?? sorted.first { names($0).contains(name) }
    }

    /// The installed MCP server a name from session records stands for (the name as written, or
    /// its tool-name spelling): the user-level one first.
    func installedMCPServer(named name: String) -> MCPServer? {
        let matches = mcpServers.filter { $0.name == name || MCPSwitches.denyRule($0.name) == "mcp__" + name }
        return matches.first { $0.scope == .global } ?? matches.first
    }

    /// Writes a planned MCP switch change (exclude lines first), then rescans.
    func applyMCPSwitch(_ plan: MCPSwitches.Plan) async throws {
        let home = HarnessEnvironment.current.homeDirectory
        _ = try await Task.detached { try MCPProjectSwitch.apply(plan, home: home) }.value
        await refresh()
    }

    /// Gives worktrees of projects with a Pi server turned off there the entry they lack
    /// (`~/.akit/mcp-off.json`). `only`: one project's main checkout, else all remembered ones.
    /// One sync at a time; one asked for meanwhile runs once after (for all projects).
    func syncMCPWorktrees(only: URL? = nil) async {
        guard DebugSnapshot.options == nil else { return }
        guard !mcpSyncRunning else {
            mcpSyncAgain = true
            return
        }
        mcpSyncRunning = true
        defer { mcpSyncRunning = false }
        var scope = only
        repeat {
            mcpSyncAgain = false
            let env = HarnessEnvironment.current
            let result = await Task.detached { [scope] in MCPProjectSwitch.syncWorktrees(only: scope, env: env) }.value
            if !result.added.isEmpty {
                mcpStates = await Task.detached { [mcpServers, projects] in MCPSwitches.statuses(of: mcpServers, projects: projects, in: env) }.value
            }
            if !result.added.isEmpty || !result.problems.isEmpty || mcpSyncNotice?.problems != result.problems {
                mcpSyncNotice = result.added.isEmpty && result.problems.isEmpty ? nil : MCPSyncNotice(added: result.added, problems: result.problems, date: .now)
            }
            scope = nil
        } while mcpSyncAgain
    }

    /// What the last worktree sync of MCP switches added and couldn't write (MCP Servers screen).
    private(set) var mcpSyncNotice: MCPSyncNotice?
    private var mcpSyncRunning = false
    private var mcpSyncAgain = false

    struct MCPSyncNotice: Equatable {
        let added: [String]
        let problems: [String]
        let date: Date
    }

    func dismissMCPSyncNotice() { mcpSyncNotice = nil }

    /// The scanned skill that lives in this folder, if any.
    func skill(inFolder folder: URL) -> Skill? {
        let real = folder.resolvingSymlinksInPath().path
        return skills.first { $0.realFolder.path == real }
    }

    /// Built-in and custom adapters, for planning installs.
    var adapters: [any HarnessAdapter] { HarnessCatalog.allAdapters(custom: customHarnesses) }

    /// Where a skill would be copied for these harnesses and scope.
    func installTargets(for harnesses: [HarnessID], scope: InstallScope) -> [InstallTarget] {
        SkillInstaller.targets(for: harnesses, scope: scope, adapters: adapters,
                               installed: installations.map(\.id), in: .current)
    }

    /// Installs a skill from skills.sh, then rescans. Returns the new skill folders.
    func install(_ request: InstallRequest, into targets: [InstallTarget], replace: Bool) async throws -> [URL] {
        let folders = try await Task.detached {
            try SkillInstaller.install(request, into: targets, replace: replace, in: .current)
        }.value
        await refresh()
        return folders
    }

    // MARK: MCP

    /// Places a new MCP server can be written to, for the installed harnesses and known projects.
    func mcpTargets() -> [MCPWriteTarget] { mcpWriteTargets }

    /// Whether AKit can change this server's file (not a plugin, not TOML, no comments).
    func canEdit(_ server: MCPServer) -> Bool {
        guard !server.isReadOnly, let target = MCPWriter.target(of: server, in: mcpWriteTargets) else { return false }
        return target.blockedReason == nil
    }

    /// Bumped after a secret is saved, so Keychain badges refresh.
    private(set) var keychainVersion = 0

    func isInKeychain(_ account: String) -> Bool {
        _ = keychainVersion
        return KeychainSecretStore().contains(account)
    }

    var envFileSourced: Bool {
        _ = keychainVersion
        return MCPWriter.isEnvFileSourced(home: HarnessEnvironment.current.homeDirectory)
    }

    /// "Set in Keychain": saves the value and exports it from ~/.akit/env.sh. Returns hints.
    /// Runs off the main thread: /usr/bin/security may wait for an unlocked Keychain.
    func storeSecret(_ value: String, for account: String) async throws -> [String] {
        defer { keychainVersion += 1 }
        let home = HarnessEnvironment.current.homeDirectory
        return try await Task.detached {
            try MCPWriter.storeSecret(value, for: account, in: KeychainSecretStore(), home: home)
        }.value
    }

    /// Stores the secrets in the Keychain, writes the server (backup first), then rescans.
    func applyMCP(_ plan: MCPWritePlan) async throws -> MCPWriter.Outcome {
        let outcome = try await MCPWriter.apply(plan, claude: installations.first { $0.id == .claudeCode },
                                                secrets: KeychainSecretStore(), env: HarnessEnvironment.current)
        keychainVersion += 1
        await refresh()
        return outcome
    }

    /// Messages of one session, read in the background.
    func transcript(of session: SessionSummary) async throws -> SessionTranscript {
        try await Self.background { try SessionReader.transcript(of: session) }
    }

    /// Lab runs in `~/.akit/lab`, newest first (reloaded by the Lab screen while it is open).
    var labRuns: [LabRun] = []
    /// Checked replay tasks of those runs, by commit.
    var labTasks: [String: ReplayTask] = [:]
    /// A start failed; the queue waits for Start instead of retrying on its own.
    var labAutoStartPaused = false
    /// The batch files of error analysis runs, by batch id (reloaded with the runs).
    var labBatches: [String: Batch] = [:]
    /// The control tasks of control runs, by task id (reloaded with the runs).
    var labControlTasks: [String: ControlTask] = [:]
    /// When the send log last changed: model calls of the Error Analysis screen and the
    /// `akit` command write it too, not only Lab runs (reloaded with the runs).
    var labSendsChanged: Date?
    /// What each run cost, by run id, from the send log (reloaded when it changes).
    var labRunCosts: [String: RunCost] = [:]
    /// Ended runs with neither sends nor an agent log to price them: not read again.
    @ObservationIgnored var labUnpricedRuns = Set<String>()

    /// Lab metrics of one Claude Code session: transcript, then git for its commits.
    func analysis(of session: SessionSummary) async throws -> SessionMetrics {
        let file = session.file, project = session.project
        return try await Task.detached(priority: .userInitiated) {
            try await LabAnalysis.analyze(file: file, project: project, env: .current)
        }.value
    }

    // MARK: Usage

    /// Token usage recorded by the installed harnesses from `since` on, read in the background.
    func usage(since: Date) async throws -> [UsageRecord] {
        let installations = installations
        return try await Self.background {
            UsageScanner.scan(installations: installations, since: since, in: .current)
        }
    }

    /// Subscription limit use (Codex: ChatGPT plan windows) from `since` on, read in the background.
    func limits(since: Date) async throws -> [LimitSample] {
        let installations = installations
        return try await Self.background {
            UsageScanner.scanLimits(installations: installations, since: since, in: .current)
        }
    }

    // MARK: System prompt

    /// Prompts caught from harnesses in this run of AKit, by harness and project.
    private(set) var capturedPrompts: [String: PromptSnapshot] = [:]

    func promptAccess(_ harness: HarnessID) -> SystemPromptAccess {
        PromptReader.access(for: harness)
    }

    /// The system prompt saved in this session, if the harness saves it.
    func recordedPrompt(in session: SessionSummary) async throws -> PromptSnapshot? {
        try await Self.background { try PromptReader.recorded(in: session) }
    }

    func capturedPrompt(harness: HarnessID, project: URL) -> PromptSnapshot? {
        capturedPrompts[Self.promptKey(harness, project)]
    }

    /// Asks the harness for its current system prompt in `project` (see PiPromptProbe).
    func capturePrompt(harness: HarnessID, project: URL) async throws {
        guard let adapter = adapter(for: harness) else { return }
        guard let prompt = try await PromptReader.capture(harness: harness, in: project, env: .current) else {
            throw NSError(domain: "AKit", code: 2, userInfo: [NSLocalizedDescriptionKey:
                "\(adapter.displayName) couldn't be started: its command was not found."])
        }
        capturedPrompts[Self.promptKey(harness, project)] = prompt
    }

    private static func promptKey(_ harness: HarnessID, _ project: URL) -> String {
        "\(harness.rawValue)|\(project.standardizedFileURL.path)"
    }

    /// Runs file reading off the main actor. Cancelling the caller (the view's task) cancels
    /// the work too, so moving through large sessions quickly doesn't pile up parsing.
    private static func background<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        let task = Task.detached(priority: .userInitiated) { try work() }
        return try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
    }

    private func adapter(for harness: HarnessID) -> (any HarnessAdapter)? {
        adapters.first { $0.id == harness }
    }

    /// Adds or replaces (same id) a custom harness. The file is re-read right before
    /// saving, so hand edits made meanwhile are kept, and a broken file is never overwritten.
    func saveCustomHarness(_ harness: CustomHarness) throws {
        try updateCustomHarnesses { list in
            var list = list
            if let index = list.firstIndex(where: { $0.id == harness.id }) {
                list[index] = harness
            } else {
                list.append(harness)
            }
            return list
        }
    }

    func removeCustomHarness(_ harness: CustomHarness) throws {
        try updateCustomHarnesses { $0.filter { $0.id != harness.id } }
    }

    private func updateCustomHarnesses(_ change: ([CustomHarness]) throws -> [CustomHarness]) throws {
        do {
            customHarnesses = try CustomHarnessStore.update(in: .current, change)
            customHarnessError = nil
        } catch {
            throw NSError(domain: "AKit", code: 1, userInfo: [NSLocalizedDescriptionKey:
                "~/.akit/harnesses.json was not changed: \(error.localizedDescription)"])
        }
        Task { await refresh() }
    }

    private func scan() async {
        let env = HarnessEnvironment.current
        let roots = projectRoots.map(env.expand)
        let brainRoot = brainRoot
        do {
            customHarnesses = try CustomHarnessStore.load(in: env)
            customHarnessError = nil
        } catch {
            customHarnessError = error.localizedDescription
        }
        let adapters = HarnessCatalog.allAdapters(custom: customHarnesses)
        let (found, scanned, projects, sessions, mcp, targets, brain, pi) = await Task.detached {
            let found = HarnessCatalog.detectAll(in: env, adapters: adapters)
            let extra = ProjectFinder.projects(inRoots: roots)
            let projects = SkillScanner.projects(installations: found, extraProjects: extra, adapters: adapters, in: env)
            async let sessions = SessionScanner.split(installations: found, in: env)
            async let mcp = MCPScanner.scan(installations: found, projects: projects, adapters: adapters, in: env)
            async let targets = MCPWriter.targets(installations: found, projects: projects, adapters: adapters, in: env)
            async let brain = Brain.load(from: brainRoot)
            // Read once per refresh: the Overview lists them, the skill scan adds their skills.
            let listing = found.contains { $0.id == .pi }
                ? HarnessCatalog.configRoot(of: .pi, in: env).map { PiPackages.list(configRoot: $0, projects: projects, in: env) }
                : nil
            let pi = (listing: listing ?? PiPackages.Listing(),
                      hidden: PiPackages.skillsHidden(projects: projects, packages: listing?.packages ?? []))
            let skills = SkillScanner.scan(installations: found, extraProjects: extra, adapters: adapters, projects: projects,
                                           piPackages: pi.listing.packages, piHidden: pi.hidden, in: env)
            let states = SkillSwitches.states(of: skills, in: env)
            let mcpResult = await mcp
            let switches = (MCPSwitches.statuses(of: mcpResult.servers, projects: projects, in: env), MCPSwitches.connectorsOff(in: env))
            return (found, (skills, states, switches), projects, await sessions, mcpResult, await targets, await brain, pi)
        }.value
        let (skills, states, switches) = scanned
        // Before anything is shown: the session list and its projects change together.
        let folders = Array(Set(sessions.sessions.compactMap { $0.project?.path }))
        let projectsRoot = projectsRoot
        let (sessionProjects, ratings) = await Task.detached {
            (SessionProjects.projectIDs(ofFolders: folders, env: env, projectsRoot: projectsRoot), Ratings.byTranscript(env: env))
        }.value
        // Everything is read before anything is shown, then set at once (with no await in
        // between), so a screen never draws half a scan. Values the scan found unchanged are not
        // set again: each set redraws every screen that reads it.
        let brainSync = brain == nil ? nil : await BrainSync.status(of: brainRoot, env: env, fetch: false)
        let brainIdentity = brain == nil ? nil : await BrainGit.ownIdentity(brain: brainRoot, env: env)
        let flowSessions = await Task.detached { SessionScanner.flowSessions(projects: projects, steps: sessions.flowSteps) }.value
        var brainProjectFolders: [String: URL] = [:], brainProjectCheckouts: [String: GitCheckout] = [:]
        if brain != nil {
            brainProjectFolders = await projectFolders(of: projects)
            let folders = brainProjectFolders
            brainProjectCheckouts = await Task.detached { folders.compactMapValues { GitCheckout.at($0) } }.value
        }
        let brainLinks = brain.map { BrainLinks.links(for: skills, brain: $0, folders: brainProjectFolders, store: projectStore) } ?? [:]
        let mcpChecks = MCPCheckStore.load(home: env.homeDirectory)

        // A work Mac keeps its project records outside the brain; list them too.
        self.brain = brain?.addingProjects(from: projectStore)
        assign(\.brainSync, brainSync)
        assign(\.brainIdentity, brainIdentity)
        assign(\.installations, found)
        assign(\.skills, skills)
        assign(\.skillStates, states)
        assign(\.piPackages, pi.listing.packages)
        assign(\.piPackageNotes, pi.listing.notes)
        assign(\.piHiddenSkills, pi.hidden)
        assign(\.projects, projects)
        assign(\.brainProjectFolders, brainProjectFolders)
        assign(\.brainProjectCheckouts, brainProjectCheckouts)
        assign(\.brainLinks, brainLinks)
        assign(\.sessions, sessions.sessions)
        assign(\.flowSessions, flowSessions)
        assign(\.sessionProjects, sessionProjects)
        assign(\.ratings, ratings)
        assign(\.mcpServers, mcp.servers)
        assign(\.mcpProblems, mcp.problems)
        assign(\.mcpWriteTargets, targets)
        assign(\.mcpStates, switches.0)
        assign(\.connectorsOff, switches.1)
        assign(\.mcpChecks, mcpChecks)
        lastScan = .now
        followLocalOnlyWorktrees()
        Task { await syncMCPWorktrees() }

        assign(\.versions, await versions(of: found, in: env))
    }

    /// Sets the value only when it differs: setting an equal one still redraws its readers.
    private func assign<Value: Equatable>(_ keyPath: ReferenceWritableKeyPath<AppModel, Value>, _ value: Value) {
        if self[keyPath: keyPath] != value { self[keyPath: keyPath] = value }
    }

    /// Each harness executable's version, by its path and modification date: an executable is
    /// asked again (`--version`, a process each) only after it changed, so a refresh after an edit
    /// starts none.
    @ObservationIgnored private var probedVersions: [String: (modified: Date, version: String?)] = [:]

    private func versions(of found: [HarnessInstallation], in env: HarnessEnvironment) async -> [HarnessID: String] {
        let known = probedVersions
        let probed = await withTaskGroup(of: (HarnessID, String, Date, String?).self) { group in
            for item in found {
                guard let exe = item.executableURL else { continue }
                group.addTask {
                    let modified = JSONLines.fileInfo(exe.resolvingSymlinksInPath()).modified
                    if let hit = known[exe.path], hit.modified == modified { return (item.id, exe.path, modified, hit.version) }
                    return (item.id, exe.path, modified, await VersionProbe.version(of: exe, in: env))
                }
            }
            var all: [(HarnessID, String, Date, String?)] = []
            for await result in group { all.append(result) }
            return all
        }
        var versions: [HarnessID: String] = [:]
        for (id, path, modified, version) in probed {
            probedVersions[path] = (modified, version)
            if let version { versions[id] = version }
        }
        return versions
    }
}

/// A session to show, by its log path, at one transcript item.
struct SessionReveal: Equatable {
    let path: String
    let step: Int
}
