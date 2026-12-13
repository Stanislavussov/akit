import AKitErrorAnalysis
import MeetingsUI
import SwiftUI

/// Sidebar groups, by the question their screens answer. The screens guide has one section
/// per group and per screen (`docs/guides/screens.ru.md`), ordered from simple to complex:
/// Now, then On This Mac, Activity, Setup, Improve.
enum SidebarGroup: String, CaseIterable, Identifiable {
    case now
    case installed
    case setup
    case activity
    case improve
    case work
    var id: Self { self }

    var title: String {
        switch self {
        case .now: "Now"
        case .installed: "On This Mac"
        case .setup: "Setup"
        case .activity: "Activity"
        case .improve: "Improve"
        case .work: "Work"
        }
    }

    var summary: String {
        switch self {
        case .now: "What needs you now, gathered from every screen, each with a link to its place"
        case .installed: "What the agents have on this Mac right now: harnesses, skills, MCP servers"
        case .setup: "What the agents should have: your brain of skills and layers, rendered into projects"
        case .activity: "How the agents worked: their saved sessions, tokens and cost"
        case .improve: "What the setup costs unused, why sessions went wrong and whether a fix helped"
        case .work: "Agents that help with your daily work: review of merge requests, a knowledge base of your services and flows, a notebook of plans and to-dos, a log of what you did"
        }
    }

    var sections: [SidebarSection] {
        switch self {
        case .now: [.attention]
        case .installed: [.overview, .skills, .skillsSh, .mcp, .instructions]
        case .setup: [.brain, .flows]
        case .activity: [.sessions, .usage, .runs]
        case .improve: [.insights, .lab, .analysis]
        // Meetings is not listed (2026-12-02, the user's request): View → Meetings and `akit://meetings`
        // links (the cat's Open Meetings in AKit, a meeting note's link in Knowledge) open it.
        case .work: [.review, .knowledge, .notebook, .worklog]
        }
    }
}

/// Sidebar sections. Their order on screen comes from `SidebarGroup`; a section in no group
/// (Meetings) opens from the menu bar or a link.
enum SidebarSection: String, Hashable, CaseIterable, Identifiable {
    case attention
    case overview
    case skills
    case skillsSh
    case mcp
    case instructions
    case sessions
    case usage
    case runs
    case insights
    case lab
    case analysis
    case brain
    case flows
    case review
    case knowledge
    case notebook
    case worklog
    case meetings
    var id: Self { self }

    var title: String {
        switch self {
        case .attention: "Attention"
        case .overview: "Overview"
        case .skills: "Skills"
        case .skillsSh: "skills.sh"
        case .mcp: "MCP Servers"
        case .instructions: "Instructions"
        case .sessions: "Sessions"
        case .usage: "Usage"
        case .runs: "Runs"
        case .insights: "Insights"
        case .lab: "Lab"
        case .analysis: "Error Analysis"
        case .brain: "Brain"
        case .flows: "Flows"
        case .review: "Review"
        case .knowledge: "Knowledge"
        case .notebook: "Notebook"
        case .worklog: "Work Log"
        case .meetings: "Meetings"
        }
    }

    /// The sidebar tooltip: what the screen is for and where it leads.
    var summary: String {
        switch self {
        case .attention: "Failed runs, code reviews, reports and eval verdicts ready to read, MCP servers that don't connect, inbox proposals: Open shows each one's place"
        case .overview: "Installed harnesses, their versions and config folders"
        case .skills: "Every skill the agents see now, by where it lives. Brain skills are edited in Brain"
        case .skillsSh: "Find a public skill on skills.sh and install it into a folder; Import Skills… in Brain adds it to your library"
        case .mcp: "MCP servers per harness and project; edited in the harness configs, secrets in the Keychain"
        case .instructions: "The AGENTS.md and CLAUDE.md files each harness loads for a session in a project, in order, with their size"
        case .sessions: "Saved conversations, newest first; open one for its tokens and Analysis. Review in Terminal… starts a Lab run"
        case .usage: "Tokens and cost per day, summed from the same session files"
        case .runs: "Flow runs Pi made in your projects: each step's state, time, tokens, deviations, checks and handoff; Stop halts a run"
        case .insights: "What the skill list costs in every request and which skills the model never calls; Apply… makes one manual in its layer"
        case .lab: "The queue of runs that start an agent or a model: reviews, replays, analysis batches, control cells; Sends logs what went out"
        case .analysis: "Recurring failure modes across many sessions, their frequencies, and whether a fix helped; its batches run in Lab"
        case .brain: "Your git repo of skills and layers; Set Up Project… renders them into a project"
        case .flows: "Multi-agent runs for Pi as a column of steps: agent, model, skills, tools, routes, gates; a layer includes a flow and Apply renders it"
        case .review: "AI review of GitLab merge requests: Pi proposes comments, you approve each, AKit adds them as your drafts"
        case .knowledge: "Notes about your services, flows and teams by space, in a local git repo that agents read; edits are committed by AKit"
        case .notebook: "Short notes, plans, to-dos and what you did today, one tab per Markdown file in the knowledge base; check boxes, images, links"
        case .worklog: "What you did, one short line at a time: the day and time are added for you; a file per day in the knowledge base, with time per kind"
        case .meetings: "Record a call or a talk by a click; OpenRouter writes the transcript, a summary and the tasks; your own Markdown tabs beside them"
        }
    }

    var icon: String {
        switch self {
        case .attention: "bell.badge"
        case .overview: "square.grid.2x2"
        case .skills: "book.closed"
        case .skillsSh: "sparkle.magnifyingglass"
        case .mcp: "server.rack"
        case .instructions: "doc.text"
        case .sessions: "bubble.left.and.bubble.right"
        case .usage: "chart.bar.xaxis"
        case .runs: "point.3.connected.trianglepath.dotted"
        case .insights: "lightbulb"
        case .lab: "flask"
        case .analysis: "stethoscope"
        case .brain: "brain"
        case .flows: "arrow.triangle.branch"
        case .review: "checklist"
        case .knowledge: "books.vertical"
        case .notebook: "note.text"
        case .worklog: "clock.badge.checkmark"
        case .meetings: "waveform"
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(SelfRebuild.self) private var rebuild
    @Environment(AppUpdate.self) private var update
    @Environment(GuideNavigator.self) private var guides
    @Environment(AskAKitModel.self) private var ask
    @Environment(\.openWindow) private var openWindow
    /// Error Analysis state lives as long as the window: the last pool judge run and rebuild
    /// stay when you leave the section, until AKit quits. Lab sheets read it too.
    @State private var analysis = AnalysisModel()
    /// Review state lives as long as the window: a review keeps running when you leave the section.
    @State private var review = ReviewModel()
    /// Knowledge state lives as long as the window: open note tabs and the commit queue's timer.
    @State private var knowledge: KnowledgeModel
    /// The notebook's tab in view; its base is the Knowledge screen's.
    @State private var notebook: NotebookModel
    /// The work log's days and entry field; its base is the Knowledge screen's.
    @State private var worklog: WorkLogModel
    /// Meetings belong to the app (H1): a recording goes on on other screens and after the window closes.
    private var meetings: MeetingsModel { MeetingsScreen.shared }

    init() {
        let knowledge = KnowledgeModel()
        _knowledge = State(initialValue: knowledge)
        _notebook = State(initialValue: NotebookModel(knowledge: knowledge))
        _worklog = State(initialValue: WorkLogModel(knowledge: knowledge))
    }

    var body: some View {
        @Bindable var model = model
        @Bindable var ask = ask
        NavigationSplitView {
            List(selection: $model.section) {
                ForEach(SidebarGroup.allCases) { group in
                    Section {
                        ForEach(group.sections) { section in
                            Label(section.title, systemImage: section.icon)
                                .badge(badge(for: section))
                                .help(section.summary)
                                .contextMenu {
                                    Button("What Is \(section.title) For?", systemImage: "book") {
                                        showGuide(section.rawValue)
                                    }
                                    AskAKitMenuItem(title: "The \(section.title) screen (sidebar item)",
                                                    facts: ["Sidebar group: \(group.title)", "Tooltip: \(section.summary)",
                                                            badge(for: section) > 0 ? "Number next to it: \(badge(for: section))" : ""],
                                                    screen: section)
                                }
                                .tag(section)
                        }
                    } header: {
                        Text(group.title).help(group.summary)
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 200, max: 280)
            .safeAreaInset(edge: .bottom) {
                if DebugSnapshot.options?.demo != true {
                    VStack(spacing: 0) {
                        UpdateButton()
                        BuildBadge(info: .current)
                    }
                }
            }
        } detail: {
            switch model.section ?? .attention {
            case .attention: AttentionView()
            case .overview: OverviewView()
            case .skills: SkillsView()
            case .skillsSh: SkillsShView()
            case .mcp: MCPView()
            case .instructions: InstructionsView()
            case .sessions: SessionsView()
            case .usage: UsageView()
            case .runs: RunsView()
            case .insights: InsightsView()
            case .lab: LabView()
            case .analysis: ErrorAnalysisView()
            case .brain: BrainView()
            case .flows: FlowsView()
            case .review: ReviewView()
            case .knowledge: KnowledgeView()
            case .notebook: NotebookView()
            case .worklog: WorkLogView()
            case .meetings: MeetingsScreen(model: meetings)
            }
        }
        .environment(review)
        .environment(knowledge)
        .environment(notebook)
        .environment(worklog)
        // Ask AKit: a chat beside every screen (Help → Ask AKit, ⌥⌘/).
        .inspector(isPresented: $ask.isOpen) {
            AskAKitPanel()
                .inspectorColumnWidth(min: 300, ideal: 380, max: 600)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Ask AKit", systemImage: "questionmark.bubble") { ask.toggle() }
                    .help("Ask what something on this screen means or how to use it (⌥⌘/)")
            }
            // The Knowledge screen has its own search field.
            if model.section != .knowledge {
                ToolbarItem(placement: .primaryAction) {
                    Button("Search Knowledge", systemImage: "text.magnifyingglass") { model.knowledgeSearchShown = true }
                        .help("Search the whole knowledge base from here (⇧⌘F); Return opens the note at the section found")
                }
            }
        }
        // Search Knowledge… (⇧⌘F): the base's sections from any screen.
        .sheet(isPresented: $model.knowledgeSearchShown) {
            KnowledgeQuickSearch()
                .environment(knowledge)
        }
        .onChange(of: model.section ?? .attention, initial: true) { _, section in ask.section = section }
        // `akit://notebook/Inbox` from Raycast or a browser: this window shows the screen and tab.
        .onOpenURL { url in
            guard let link = AppLink(url) else { return }
            // `akit://lab?item=…` from `akit attention`: the place of one item.
            if let place = link.place {
                model.open(place, review: review, knowledge: knowledge)
                return
            }
            if let action = link.meetingAction {
                Task { await MeetingsScreen.perform(action) }
                return
            }
            model.section = link.section
            if let id = link.meetingID { MeetingsScreen.shared.open(id, tab: link.meetingTab) }
            if let tab = link.tab { notebook.request(tab) }
            if link.section == .worklog { worklog.open(kind: link.kind, add: link.add) }
        }
        .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
        // Mode names and definitions, and the ids made from them or from prompts, come from
        // sessions: never sent as screen data.
        .onAppear {
            ask.sessionTexts = { [analysis] in
                analysis.data.modes.flatMap { [$0.name, $0.definition] }
                    + analysis.data.controlTasks.filter { if case .commit = $0.source { false } else { true } }.flatMap { [$0.title, $0.prompt] }
            }
        }
        .environment(analysis)
        // Skill switch changes (Skills, Insights): one sheet for the whole window.
        .skillSwitchSheet(model)
        .skillInvocationSheet(model)
        // MCP switch changes (MCP Servers, Insights).
        .mcpSwitchSheet(model)
        // A newer AKit in the source folder: the Update button above the build badge.
        .task { if DebugSnapshot.options == nil { await update.watch() } else { await update.check() } }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await update.checkSoon() }
            // agent-first.md, step 2: what the watcher missed (the Mac slept, a stream failed) shows on return.
            if DebugSnapshot.options == nil, model.lastScan.map({ Date.now.timeIntervalSince($0) > 10 }) ?? false {
                Task { await model.followDisk() }
            }
        }
        // Agent changes: a rescan about a second after the setup's files change.
        .task { model.watchSetup() }
        // Meetings' settings changed outside (its recorder, a hand edit): the screen reads them again.
        .onChange(of: model.lastScan) { MeetingsScreen.shared.reloadSettings() }
        // Lab runs start and end outside AKit: keep the badge and the queue current.
        .task { if DebugSnapshot.options == nil { await model.watchLab() } else { await model.reloadLab() } }
        // Attention: runs, reviews and checks end outside AKit; its badge stays current.
        .task { if DebugSnapshot.options == nil { await model.watchAttention() } else { await model.reloadAttention() } }
        // A scan gives the projects (their flow runs) and the brain (its layers' verdicts).
        .onChange(of: model.lastScan) { Task { await model.reloadAttention() } }
        // Review runs unused for 14 days give their worktrees back (R61).
        .task { if DebugSnapshot.options == nil { await review.watchCleanup() } }
        .overlay(alignment: .bottom) {
            if rebuild.state == .building {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(rebuild.target == .install ? "Updating AKit… It restarts when the new version is installed."
                                                    : "Rebuilding AKit… It restarts when the build is done.")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.regularMaterial, in: Capsule())
                .padding(.bottom, 16)
            } else if let notice = model.diagnosticsNotice {
                Label(notice, systemImage: "stethoscope")
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.bottom, 16)
            }
        }
        .alert(rebuild.target == .install ? "Couldn't update AKit" : "Couldn't rebuild AKit", isPresented: Binding(get: { rebuildError != nil },
                                                             set: { if !$0 { rebuild.dismissError() } })) {
            Button("OK") { rebuild.dismissError() }
        } message: {
            Text(rebuildError ?? "")
        }
    }

    private func showGuide(_ section: String) {
        guides.show(.screens, section: section)
        openWindow(id: GuideView.windowID)
    }

    private func badge(for section: SidebarSection) -> Int {
        switch section {
        case .attention: model.attentionShown.filter { $0.level != .ready }.count
        case .skills: model.skills.count
        case .mcp: model.mcpServers.count
        case .lab: model.labRuns.filter { $0.status == .running || $0.status == .queued }.count
        default: 0
        }
    }

    private var rebuildError: String? {
        if case .failed(let message) = rebuild.state { return message }
        return nil
    }
}
