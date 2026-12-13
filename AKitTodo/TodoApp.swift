import AKitKnowledge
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
        app.mainMenu = editMenu()
        app.run()
    }

    /// ⌘V, ⌘C, ⌘Z … in the window: AppKit sends them only through a main menu's items, even when an
    /// app without a Dock icon never shows its menu bar. Without one ⌘V pasted nothing.
    private static func editMenu() -> NSMenu {
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let item = NSMenuItem()
        item.submenu = edit
        let menu = NSMenu()
        menu.addItem(item)
        return menu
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

    /// `--snapshot OUT [--open URL]… [--paste FILE | --paste-image PNG | --paste-text TEXT]… [--submit]`:
    /// draws the window into a PNG without screen recording once the edits are written, and quits,
    /// like AKit's `make snapshot`. The pastes go into the new-task field from a pasteboard of their
    /// own (the clipboard stays as it is; text that isn't JSON is typed); `--submit` is Return.
    private func capture(to file: URL) async {
        show()
        try? await Task.sleep(for: .milliseconds(300))
        pasteForSnapshot()
        await model.settled()
        try? await Task.sleep(for: .seconds(1))
        guard let view = window?.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(1) }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: file)
        exit(0)
    }

    private func pasteForSnapshot() {
        let arguments = ProcessInfo.processInfo.arguments
        guard let field = window?.contentView.flatMap(Self.field) else { return }
        let board = NSPasteboard(name: NSPasteboard.Name("dev.ussov.akit.todo.snapshot"))
        defer { board.releaseGlobally() }
        for (index, flag) in arguments.enumerated() where arguments.indices.contains(index + 1) {
            let value = arguments[index + 1]
            board.clearContents()
            switch flag {
            case "--paste": board.writeObjects([URL(filePath: value) as NSURL])
            case "--paste-image": board.setData(try? Data(contentsOf: URL(filePath: value)), forType: .png)
            case "--paste-text": board.setString(value, forType: .string)
            default: continue
            }
            if !field.take(board), flag == "--paste-text" { field.insertText(value, replacementRange: field.selectedRange()) }
        }
        if arguments.contains("--submit") { (field.delegate as? TaskTextArea.Coordinator)?.parent.onSubmit() }
    }

    private static func field(in view: NSView) -> PastingTextView? {
        view as? PastingTextView ?? view.subviews.lazy.compactMap(field).first
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        show()
        return false
    }

    /// `akit-todo://` or `akit-todo://show` shows the window, `akit-todo://toggle` shows or hides it,
    /// `akit-todo://add?text=…[&tab=…]` adds a task without showing it (a Raycast quicklink with an
    /// argument).
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.scheme?.lowercased() == "akit-todo" {
            switch url.host(percentEncoded: false)?.lowercased() {
            case "toggle": toggle()
            case "add":
                let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
                let text = items.first { $0.name == "text" }?.value ?? ""
                // The Todo tab unless `tab=` names another: a quicklink's tasks land in one place.
                model.add(text, to: items.first { $0.name == "tab" }?.value ?? KnowledgeTodo.defaultTab)
                if window?.isVisible != true { NSApp.hide(nil) }
            default: show()
            }
        }
    }

    /// ⌃⌥T, the button, `akit-todo://toggle`: the window in sight hides, one under other windows
    /// comes forward. In sight, not only active: macOS may leave AKit Todo inactive after `show()`,
    /// and then the same keys showed it again and again.
    func toggle() {
        if let window, window.isVisible, NSApp.isActive || window.occlusionState.contains(.visible) { window.close() } else { show() }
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
