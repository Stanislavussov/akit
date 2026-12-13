import Foundation

/// AKit's base settings, the same for the app and the `akit` command: `~/.akit/config.json`
/// (agent-first.md, AF1). A field left out means its default. Read without a lock (a write
/// replaces the file in one step); every change goes through `update`, under a lock, so the
/// app and the command never write over each other's edits.
public struct AKitConfig: Codable, Sendable, Equatable {
    /// The brain repo folder, `~/…` allowed; nil: `~/.akit/registry`.
    public var brain: String?
    /// The folders searched for projects, `~/…` allowed; the first one is the base of `local/…`
    /// project ids. nil: the default (`~/Projects`).
    public var projectRoots: [String]?

    public init(brain: String? = nil, projectRoots: [String]? = nil) {
        self.brain = brain
        self.projectRoots = projectRoots
    }

    public struct Failure: Error, LocalizedError {
        public let message: String
        public var errorDescription: String? { message }
    }

    /// Where the project folders came from.
    public enum Source: String, Sendable, Codable {
        /// `AKIT_PROJECTS_ROOT`, one folder for this run.
        case environment
        case config
        /// The app's setting from before `config.json`, read for one release.
        case app
        case defaults
    }

    public struct ProjectRoots: Sendable, Equatable {
        /// Never empty.
        public let roots: [String]
        public let source: Source
    }

    public static func file(env: HarnessEnvironment) -> URL { env.homeDirectory.appending(path: ".akit/config.json") }

    /// The saved settings; empty when there is no file. A file that can't be read or decoded
    /// throws: falling back to the defaults would quietly switch to another brain.
    public static func load(env: HarnessEnvironment) throws -> AKitConfig {
        let url = file(env: env)
        guard FileManager.default.fileExists(atPath: url.path) else { return AKitConfig() }
        do {
            return try JSONDecoder().decode(AKitConfig.self, from: Data(contentsOf: url))
        } catch {
            throw Failure(message: "\(FileWalk.tilde(url, home: env.homeDirectory)) can't be read (\(error.localizedDescription)); "
                              + "fix or move it.")
        }
    }

    /// Reads the file, lets `change` edit it and writes it back, under `config.json.lock`. A file
    /// that can't be read is never replaced. Returns the settings now on disk. Waits up to 2 s
    /// while another writer holds the lock: never call it on the main actor.
    @discardableResult
    public static func update(env: HarnessEnvironment, _ change: (inout AKitConfig) throws -> Void) throws -> AKitConfig {
        let url = file(env: env)
        guard let lock = try FileLock.acquire(url.appendingPathExtension("lock"), timeout: 2) else {
            throw Failure(message: "\(FileWalk.tilde(url, home: env.homeDirectory)) is being changed by another AKit; try again.")
        }
        defer { lock.release() }
        var config = try load(env: env)
        let before = config
        try change(&config)
        guard config != before else { return config }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try (encoder.encode(config) + Data("\n".utf8)).write(to: url, options: .atomic)
        return config
    }

    /// The project folders the command uses: `AKIT_PROJECTS_ROOT`, else the config's
    /// `projectRoots`, else `app` (the app's setting from before `config.json`), else `defaults`.
    /// An empty list counts as not set.
    public static func projectRoots(env: HarnessEnvironment, app: [String]?, defaults: [String]) throws -> ProjectRoots {
        if let override = env.variables["AKIT_PROJECTS_ROOT"], !override.isEmpty {
            return ProjectRoots(roots: [override], source: .environment)
        }
        if let saved = try load(env: env).projectRoots, !saved.isEmpty {
            return ProjectRoots(roots: saved, source: .config)
        }
        if let app, !app.isEmpty { return ProjectRoots(roots: app, source: .app) }
        return ProjectRoots(roots: defaults, source: .defaults)
    }
}
