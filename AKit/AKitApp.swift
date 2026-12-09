import AKitDoctor
import MeetingsBackground
import SwiftUI

/// App entry point.
@main
struct AKitApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model: AppModel
    @State private var rebuild = SelfRebuild()
    @State private var update = AppUpdate()
    @State private var guides = GuideNavigator()
    @State private var ask: AskAKitModel

    init() {
        // A window tab's "+" would open a second main window.
        NSWindow.allowsAutomaticWindowTabbing = false
        // Tooltips (.help) show at once, not after about a second: the toolbar buttons are
        // icons, and the tooltip says what each does. Registered, so nothing is written.
        UserDefaults.standard.register(defaults: ["NSInitialToolTipDelay": 100])
        let model = AppModel()
        _model = State(initialValue: model)
        _ask = State(initialValue: AskAKitModel(app: model))
    }

    var body: some Scene {
        // One main window: the screen in view (AppModel.section) and Ask AKit's chat belong to
        // the app, so a second window would only mirror the first (File → New Window is gone).
        // A WindowGroup, not a Window: a Dock click reopens it after it was closed.
        WindowGroup("AKit", id: GuideView.mainWindowID) {
            Group {
                // The Settings and Guide windows can't be captured; `--settings` and `--guide <section>`
                // show their views in the main one.
                if DebugSnapshot.options?.settings == true {
                    SettingsView()
                } else if DebugSnapshot.options?.guide != nil {
                    GuideView()
                } else {
                    RootView()
                }
            }
                .environment(model)
                .environment(rebuild)
                .environment(update)
                .environment(guides)
                .environment(ask)
                .frame(minWidth: 820, minHeight: 520)
                .task {
                    if SelfRebuild.requestedAtLaunch {
                        await rebuild.rebuildAndRelaunch()
                    }
                    FocusReturn.shared.start()
                    await model.refresh()
                    // Meetings: recordings cut by a quit are mixed and transcribed at launch.
                    if DebugSnapshot.options == nil {
                        // M42: Background on but the recorder not running (it quit, or no login item): start it.
                        Task.detached { BackgroundRecorder.startIfOn() }
                        // NB11: Todo Window on but AKit Todo not running (it quit, AKit moved) or older than
                        // this AKit (an update): start it.
                        Task.detached { await TodoHelper.startIfOn() }
                        await MeetingsScreen.shared.load()
                    }
                    if let snapshot = DebugSnapshot.options {
                        await DebugSnapshot.captureAndQuit(snapshot)
                    }
                }
        }
        .commands {
            // The standard panel would show MARKETING_VERSION; AKit is versioned by date tags.
            CommandGroup(replacing: .appInfo) {
                Button("About AKit") {
                    NSApplication.shared.orderFrontStandardAboutPanel(options: [
                        .applicationVersion: BuildInfo.current.version ?? "unknown",
                        .version: "",
                    ])
                }
                Button(rebuild.state == .building || update.isUpdating ? "Updating…" : update.title) { update.start(rebuild) }
                    .disabled(!update.hasUpdate || rebuild.state == .building || update.isUpdating)
                    .help(update.fromRelease ? "Download the newer AKit release from GitHub and restart"
                          : "Build the newer AKit in its source folder and restart")
                Button("Check for Updates") { Task { await update.check() } }
                    .disabled(!update.isAvailable)
                    .help(update.fromRelease ? "Look for a newer AKit release on GitHub"
                          : "Look for new commits on this build's branch in its source folder")
            }
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .textEditing) {
                Divider()
                Button("Search Knowledge…") { model.knowledgeSearchShown = true }
                    .keyboardShortcut("f", modifiers: [.command, .shift])
                    .help("Search the whole knowledge base from any screen and open the note at the section found")
            }
            CommandGroup(after: .toolbar) {
                Button("Refresh") { Task { await model.refresh() } }
                    .keyboardShortcut("r")
                Button("New Work Log Entry") {
                    model.section = .worklog
                    WorkLogModel.current?.focusRequest += 1
                }
                .keyboardShortcut("l")
                .help("Show the Work Log with the cursor in its entry field")
                // The Meetings screen has no sidebar item: this is its way in from the app.
                Button("Meetings") { model.section = .meetings }
                    .help("Show the Meetings screen: recorded calls and talks with their transcript, summary and tasks")
            }
            CommandGroup(replacing: .help) {
                Button(ask.isOpen ? "Hide Ask AKit" : "Ask AKit") { ask.toggle() }
                    .keyboardShortcut("/", modifiers: [.command, .option])
                    .help("A side panel that answers what something on the screen means, from AKit's guides")
                Divider()
                GuideMenuItems(navigator: guides)
                Divider()
                Button("Copy Diagnostics") {
                    Task {
                        let report = await model.diagnostics()
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(report, forType: .string)
                        model.showDiagnosticsNotice("Diagnostics copied: what AKit sees on this Mac, without secrets")
                    }
                }
                .help("Copy a read-only report of AKit, the brain, the harnesses and the projects (the same as akit doctor)")
                Divider()
                ForEach(IssueReport.allCases, id: \.self) { kind in
                    Button(kind.menuTitle) {
                        // Not operatingSystemVersionString: that one is in the user's language.
                        let os = ProcessInfo.processInfo.operatingSystemVersion
                        let system = "macOS \(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"
                        NSWorkspace.shared.open(kind.url(appVersion: BuildInfo.current.version, system: system))
                    }
                    .help("Open a new GitHub issue in the browser, with a template and the AKit version filled in")
                }
            }
            CommandMenu("Develop") {
                Button(rebuild.state == .building ? "Rebuilding…" : "Rebuild and Relaunch") {
                    Task { await rebuild.rebuildAndRelaunch() }
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(!rebuild.isAvailable || rebuild.state == .building)
                Divider()
                Text("\(BuildInfo.current.isProduction ? "Production" : "Development") \(BuildInfo.current.version ?? "")")
                if let revision = BuildInfo.current.revision {
                    Text("Branch \(revision)")
                }
                if let path = BuildInfo.current.sourceURL?.tildePath {
                    Text("Built from \(path)")
                }
            }
        }

        Settings {
            SettingsView()
                .environment(model)
                .environment(guides)
        }

        Window("Guide", id: GuideView.windowID) {
            GuideView()
                .environment(model)
                .environment(guides)
        }
        .defaultSize(width: 820, height: 860)

        // Open Diff Window of an Inbox proposal: its diff, big enough to read. Not restored at
        // launch: the proposal may be gone by then.
        WindowGroup("Proposal Diff", id: ProposalDiffWindow.id, for: ProposalDiff.self) { $diff in
            if let diff { ProposalDiffWindow(diff: diff) }
        }
        .defaultSize(width: 1100, height: 860)
        .restorationBehavior(.disabled)

        // Open in New Window of a board card or a note (K44): the note beside the board or the
        // code. Not restored at launch: the note may be gone by then.
        WindowGroup("Note", id: NoteWindow.id, for: NoteWindowRef.self) { $ref in
            if let ref { NoteWindow(ref: ref) }
        }
        .defaultSize(width: 760, height: 860)
        .restorationBehavior(.disabled)
    }
}

/// Quit: AKit answers "later", commits what waits in the knowledge bases' commit queues (U2),
/// all within 5 s, then lets the app go. What a hung flush didn't commit stays pending in the
/// base's `.akit-pending.json` for the next launch.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Task { @MainActor in
            // M27: whisper or Pi of a local run end with the app, and Stop below starts no new run.
            MeetingsScreen.shared.prepareToQuit()
            // M7: a running recording is stopped and its last piece mixed before AKit goes.
            if MeetingsScreen.shared.isRecording {
                await KnowledgeModel.within(seconds: 5) { await MeetingsScreen.shared.stop() }
            }
            await KnowledgeModel.within(seconds: 5) {
                // The open map's change still waiting for its post is saved first (N5), then committed.
                await KnowledgeModel.flushBeforeQuit()
            }
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
