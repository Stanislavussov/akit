import AKitHarnesses
import CoreServices
import Foundation

/// Watches what the scan reads (`SetupWatch`: the brain, `~/.akit`, the skill folders, the
/// harnesses' settings) while the app runs, so a change an agent makes through `akit` shows
/// without ⌘R (agent-first.md, step 2): after a quiet second `onChange` runs once. Used on the
/// main thread only; the stream stops when the watcher goes away.
final class SetupWatcher: @unchecked Sendable {
    let watch: SetupWatch
    private var stream: FSEventStreamRef?
    private var pending: Task<Void, Never>?
    private let onChange: @MainActor () -> Void

    @MainActor
    init(watch: SetupWatch, onChange: @escaping @MainActor () -> Void) {
        self.watch = watch
        self.onChange = onChange
        start()
    }

    deinit {
        pending?.cancel()
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
    }

    @MainActor
    private func start() {
        var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil,
                                           copyDescription: nil)
        let callback: FSEventStreamCallback = { _, info, _, paths, _, _ in
            guard let info else { return }
            let watcher = Unmanaged<SetupWatcher>.fromOpaque(info).takeUnretainedValue()
            let changed = (unsafeBitCast(paths, to: NSArray.self) as? [String]) ?? []
            // The stream runs on the main queue.
            MainActor.assumeIsolated { watcher.received(changed) }
        }
        // File events: every changed file is named, so `matters` can tell a setting from a session log.
        let flags = FSEventStreamCreateFlags(kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagFileEvents)
        guard let stream = FSEventStreamCreate(nil, callback, &context, watch.roots.map(\.path) as CFArray,
                                               FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.2, flags) else { return }
        FSEventStreamSetDispatchQueue(stream, .main)
        guard FSEventStreamStart(stream) else {
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
            return
        }
        self.stream = stream
    }

    /// Waits for a quiet second (`akit apply` writes many files, an editor saves in steps), then
    /// reports once.
    @MainActor
    private func received(_ paths: [String]) {
        guard paths.contains(where: watch.matters) else { return }
        pending?.cancel()
        pending = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, let self else { return }
            self.pending = nil
            self.onChange()
        }
    }
}
