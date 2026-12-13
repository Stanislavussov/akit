import AKitFoundation
import Foundation

/// What the app watches to see a change an agent made through `akit` or by hand (agent-first.md,
/// step 2): the brain, `~/.akit`, the global skill folders, the harnesses' own settings and the
/// Meetings settings. Only the files the screens read count, so a harness writing its sessions,
/// caches or packages doesn't rescan the app. Paths are compared with links resolved, as FSEvents
/// names them.
public struct SetupWatch: Sendable, Equatable {
    public struct Root: Sendable, Equatable {
        /// A folder or one file, links resolved.
        public let path: String
        /// Paths under the folder that don't count, relative to it…
        public let skipped: [String]
        /// …except these, which screens show: Lab settings, eval verdicts, the knowledge bases' folders.
        public let kept: [String]
    }

    public let roots: [Root]

    /// `~/.akit`'s folders that have their own watcher or change all the time.
    static let skippedInAKit = ["index", "lab", "cache", "backups", "local/backups", "local/knowledge", "local/knowledge-ask",
                                "local/flows", "local/review/runs", "local/review/repos", "local/insights"]
    static let keptInAKit = ["lab/settings.json", "lab/evals/verdicts", "local/knowledge/bases.json"]
    /// The Meetings app's settings (`MeetingsSettings.defaultFile`, written here because AKitCore
    /// doesn't depend on the Meetings package, M1); not its models or transcripts.
    static let meetingsSettings = "Library/Application Support/Meetings/settings.json"
    /// What Pi's scan reads in its config folder; not its sessions, packages, caches or sign-ins.
    static let readInPi = ["settings.json", "mcp.json", "AGENTS.md", "SYSTEM.md", "extensions", "skills", "prompts", "flows"]

    public init(env: HarnessEnvironment, brain: URL) {
        let home = env.homeDirectory, pi = env.piAgentDirectory
        let akit = (home.appending(path: ".akit"), Self.skippedInAKit, Self.keptInAKit)
        let wanted: [(URL, [String], [String])] = [(brain, [], []), akit,
                                                   (home.appending(path: ".agents/skills"), [], []), (home.appending(path: ".claude/skills"), [], []),
                                                   (home.appending(path: ".claude/settings.json"), [], []), (home.appending(path: ".claude.json"), [], []),
                                                   (home.appending(path: Self.meetingsSettings), [], [])]
            + Self.readInPi.map { (pi.appending(path: $0), [], []) }
        var roots: [Root] = []
        for (url, skipped, kept) in wanted {
            let path = FileWalk.realPath(url) ?? url.standardizedFileURL.path
            if !roots.contains(where: { $0.path == path }) { roots.append(Root(path: path, skipped: skipped, kept: kept)) }
        }
        self.roots = roots
    }

    /// Whether a changed path means the setup may have changed: under a root and not skipped,
    /// not inside a `.git` folder (a commit or fetch touches hundreds of files there) and not a
    /// lock file.
    public func matters(_ path: String) -> Bool {
        guard !path.hasSuffix(".lock"), !path.split(separator: "/").contains(".git") else { return false }
        return roots.contains { root in
            if path == root.path { return true }
            guard path.hasPrefix(root.path + "/") else { return false }
            let relative = path.dropFirst(root.path.count + 1)
            func under(_ prefix: String) -> Bool { relative == prefix || relative.hasPrefix(prefix + "/") }
            return root.kept.contains(where: under) || !root.skipped.contains(where: under)
        }
    }
}
