import AppKit
import Carbon.HIToolbox
import MeetingsBackground

/// AKit Todo (docs/design/notebook.md, NB11): the notebook's `Todo` tab as tasks by day in a small
/// window of its own process, apart from AKit: no Dock icon (LSUIElement), opened by ⌃⌥T in any
/// app, by a small floating button or by an `akit-todo://` link (Raycast). Every edit is written
/// into the notebook at once (`KnowledgeTodo`) and committed with AKit's commit queue. AKit carries
/// it in `Contents/Library/LoginItems`; the Notebook screen's Todo Window turns it on.
@main
@MainActor
final class TodoDelegate: NSObject, NSApplicationDelegate {
    static let bundleID = "dev.ussov.akit.todo"

    static func main() {
        let app = NSApplication.shared
        let delegate = TodoDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    let model = TodoModel()
    private var window: TodoWindow?
    private var button: FloatingButton?
    private var hotKey: GlobalHotKey?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let arguments = ProcessInfo.processInfo.arguments
        let snapshot = arguments.firstIndex(of: "--snapshot").flatMap { arguments.indices.contains($0 + 1) ? URL(filePath: arguments[$0 + 1]) : nil }
        // One AKit Todo: a second copy (another AKit build's) quits. A snapshot run is no copy.
        if snapshot == nil, NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundleID).contains(where: { $0 != .current }) {
            NSApp.terminate(nil)
            return
        }
        window = TodoWindow(model: model) { [weak self] in self?.didHide() }
        button = FloatingButton(toggle: { [weak self] in self?.toggle() }, menu: menu())
        model.start()
        if let snapshot {
            Task { await capture(to: snapshot) }
            return
        }
        // @FIXME: reuses Meetings' hotkey (MeetingsBackground has no dependencies and AKit links it
        // already); if Meetings leaves this repo, AKit Todo needs its own copy of GlobalHotKey.
        hotKey = GlobalHotKey(keyCode: UInt32(kVK_ANSI_T), modifiers: UInt32(controlKey | optionKey)) { [weak self] in self?.toggle() }
        if arguments.contains("--show") { show() }
    }

    /// Snapshot checks (with a made-up HOME): `--open URL` goes where a link that launches AKit Todo
    /// goes, before the launch finishes.
    func applicationWillFinishLaunching(_ notification: Notification) {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("--snapshot") else { return }
        let urls = arguments.indices.filter { arguments[$0] == "--open" && arguments.indices.contains($0 + 1) }.compactMap { URL(string: arguments[$0 + 1]) }
        if !urls.isEmpty { application(NSApp, open: urls) }
    }

    /// `--snapshot OUT [--open URL]…`: draws the window into a PNG without screen recording once the
    /// edits are written, and quits, like AKit's `make snapshot`.
    private func capture(to file: URL) async {
        show()
        await model.settled()
        try? await Task.sleep(for: .seconds(1))
        guard let view = window?.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(1) }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: file)
        exit(0)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        show()
        return false
    }

    /// `akit-todo://` or `akit-todo://show` shows the window, `akit-todo://toggle` shows or hides it,
    /// `akit-todo://add?text=…` adds a task without showing it (a Raycast quicklink with an argument).
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.scheme?.lowercased() == "akit-todo" {
            switch url.host(percentEncoded: false)?.lowercased() {
            case "toggle": toggle()
            case "add":
                let text = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "text" }?.value ?? ""
                model.add(text)
                if window?.isVisible != true { NSApp.hide(nil) }
            default: show()
            }
        }
    }

    func toggle() {
        if window?.isVisible == true && NSApp.isActive { window?.close() } else { show() }
    }

    func show() {
        guard let window else { return }
        model.reload()
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        model.focusNewTask += 1
    }

    /// The window closed (Esc, ⌃⌥T, its close button): the app it came from gets the keys back, and
    /// what is pending is committed.
    private func didHide() {
        NSApp.hide(nil)
        Task { await model.commit() }
    }

    private func menu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(withTitle: "Show Todo", action: #selector(showFromMenu), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit AKit Todo", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        return menu
    }

    @objc private func showFromMenu() { show() }

    func applicationWillTerminate(_ notification: Notification) {
        hotKey?.unregister()
    }
}
