import AppKit

/// AKit Todo (docs/design/notebook.md, NB11), the Todo tab's small window that AKit carries in
/// `Contents/Library/LoginItems`. The Notebook screen's Todo Window turns it on (started now and at
/// every login) or off (quit, not started again). The login start is a launch agent only: macOS's
/// login item service doesn't find an ad-hoc signed helper on every Mac (Meetings Recorder, M42).
enum TodoHelper {
    static let bundleID = "dev.ussov.akit.todo"
    static let agentLabel = "dev.ussov.akit.todo"

    static var appURL: URL { Bundle.main.bundleURL.appending(path: "Contents/Library/LoginItems/AKit Todo.app") }

    static var agentFile: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/LaunchAgents/\(agentLabel).plist")
    }

    /// This AKit carries AKit Todo (a build of this checkout or a release).
    static var isAvailable: Bool { FileManager.default.fileExists(atPath: appURL.path) }

    static var isOn: Bool { FileManager.default.fileExists(atPath: agentFile.path) }

    static var runs: Bool {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).contains { !$0.isTerminated }
    }

    static func set(_ on: Bool) throws {
        if on {
            try writeAgent()
            launch(show: true)
        } else {
            try? FileManager.default.removeItem(at: agentFile)
            for app in NSRunningApplication.runningApplications(withBundleIdentifier: bundleID) { app.terminate() }
        }
    }

    /// At AKit's launch: when Todo Window is on, the launch agent follows AKit's place (an update, a
    /// move), an AKit Todo that isn't running is started, and one started before this AKit's copy
    /// was put in place (an update) is quit and started again from it.
    static func startIfOn() async {
        guard isOn, isAvailable else { return }
        try? writeAgent()
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).filter { !$0.isTerminated }
        if let placed, running.contains(where: { ($0.launchDate ?? .distantFuture) < placed }) {
            for app in running { app.terminate() }
            // A second AKit Todo quits while the first runs: the old one is gone first (5 s at most).
            let ids = running.map(\.processIdentifier)
            for _ in 0..<50 where ids.contains(where: { kill($0, 0) == 0 }) {
                try? await Task.sleep(for: .milliseconds(100))
            }
        } else if !running.isEmpty {
            return
        }
        launch(show: false)
    }

    /// When this AKit's AKit Todo was put in place: its program's change time, which a copy or an
    /// unzip (an update, `make install`) sets to that moment whatever modification date it keeps.
    static var placed: Date? {
        try? Bundle(url: appURL)?.executableURL?.resourceValues(forKeys: [.attributeModificationDateKey]).attributeModificationDate
    }

    /// Starts AKit Todo without bringing it forward, or with its window shown.
    static func launch(show: Bool) {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = show
        configuration.addsToRecentItems = false
        if show { configuration.arguments = ["--show"] }
        NSWorkspace.shared.openApplication(at: appURL, configuration: configuration)
    }

    /// `open -g` of the AKit Todo inside this AKit, at login. Written again when AKit moved.
    static func writeAgent() throws {
        let plist: [String: Any] = [
            "Label": agentLabel,
            "ProgramArguments": ["/usr/bin/open", "-g", appURL.path],
            "RunAtLoad": true,
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        if (try? Data(contentsOf: agentFile)) == data { return }
        try FileManager.default.createDirectory(at: agentFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: agentFile, options: .atomic)
    }
}
