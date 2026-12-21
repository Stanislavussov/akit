import AKitFoundation
import AKitLab
import Foundation

/// The app's part of the call log (docs/design/agent-reports.md, "AKit itself"): each error it
/// shows and each screen it opens, in `~/.akit/local/usage.jsonl`. Snapshots write nothing.
enum AppUsageLog {
    static func screen(_ section: SidebarSection) {
        write(UsageLog.Record(time: .now, kind: .screen, part: section.rawValue))
    }

    /// The message of an error the app shows, logged with the view's file and the function first.
    static func shown(_ error: Error, file: String = #fileID, function: String = #function) -> String {
        let message = error.localizedDescription
        guard !(error is CancellationError) else { return message }
        let view = URL(filePath: file).deletingPathExtension().lastPathComponent
        write(UsageLog.Record(time: .now, kind: .app, part: view, action: function, error: message))
        return message
    }

    private static func write(_ record: UsageLog.Record) {
        guard DebugSnapshot.options == nil else { return }
        try? UsageLog.append([record], env: .current)
    }
}
