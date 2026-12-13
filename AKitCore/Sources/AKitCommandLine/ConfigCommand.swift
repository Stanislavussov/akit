import AKitBrain
import AKitFoundation
import AKitHarnesses
import AKitKnowledge
import Foundation

/// `akit config …`: the settings the app and the command share (agent-first.md, step 1).
extension AKitCLI {
    static let configUsage = """
        akit config — the settings the app and the command share (~/.akit/config.json)

          akit config [--json]            The brain folder, the project folders (the first is the base
                                          of the ids of projects without a git remote) and where each
                                          comes from, and whether knowledge and meetings are backed up
                                          to the brain
          akit config set brain DIR [--yes]
                                          Use DIR as the brain repo (Settings → Brain repo)
          akit config set project-roots DIR [DIR…] [--yes]
                                          Look for projects two levels deep in these folders
                                          (Settings → Project folders)
          akit config set backup on|off [--yes]
                                          Back up knowledge and meetings to the brain (Settings)
          akit config reset brain|project-roots [--yes]
                                          Back to the default: ~/.akit/registry, ~/Projects

        Without --yes a change is only shown. The app reads the brain and the project folders when
        it starts. AKIT_PROJECTS_ROOT still overrides the project folders for one run.
        """

    /// What `akit config` shows.
    struct ConfigShown: Encodable {
        let file: String
        let brain: String
        /// `config` or `defaults`.
        let brainSource: String
        let projectRoots: [String]
        /// `environment`, `config`, `app` (the app's setting from before config.json) or `defaults`.
        let projectRootsSource: String
        let backup: Bool
    }

    enum ConfigChange {
        /// nil: the default.
        case brain(String?)
        case projectRoots([String]?)
        case backup(Bool)
    }

    static func config(_ arguments: [String], env: HarnessEnvironment, cwd: URL, projectRoots: [URL],
                       out: (String) -> Void) throws -> Int32 {
        var args = Arguments(arguments)
        if args.flag("--help") || args.flag("-h") {
            out(configUsage)
            return 0
        }
        let json = args.flag("--json"), yes = args.flag("--yes")
        let action = args.positional()
        try refuse([(json && action != nil, "--json"), (yes && action == nil, "--yes")],
                   command: ["config", action].compactMap { $0 }.joined(separator: " "))
        let change: ConfigChange
        switch action {
        case nil:
            try args.finish()
            let shown = try configShown(env: env, projectRoots: projectRoots)
            out(json ? encode(shown) : configText(shown))
            return 0
        case "set":
            change = try configSetting(&args, env: env, cwd: cwd)
        case "reset":
            switch args.positional() {
            case "brain": change = .brain(nil)
            case "project-roots": change = .projectRoots(nil)
            default: throw Failure(message: "Reset what? akit config reset brain|project-roots.")
            }
        case let other:
            throw Failure(message: "Unknown “akit config \(other ?? "")”. Run akit config --help.")
        }
        try args.finish()
        return try applyConfig(change, yes: yes, env: env, out: out)
    }

    private static func configSetting(_ args: inout Arguments, env: HarnessEnvironment, cwd: URL) throws -> ConfigChange {
        func folder(_ text: String) throws -> String {
            let url = resolve(text, cwd: cwd, env: env)
            guard FileWalk.isDirectory(url) else { throw Failure(message: "\(text) is not a folder.") }
            return FileWalk.tilde(url, home: env.homeDirectory)
        }
        switch args.positional() {
        case "brain":
            guard let text = args.positional() else { throw Failure(message: "Which folder? akit config set brain DIR.") }
            let path = try folder(text)
            return .brain(path == Brain.defaultPath ? nil : path)
        case "project-roots":
            var paths: [String] = []
            while let text = args.positional() {
                let path = try folder(text)
                if !paths.contains(path) { paths.append(path) }
            }
            guard !paths.isEmpty else { throw Failure(message: "Which folders? akit config set project-roots DIR [DIR…].") }
            return .projectRoots(paths == ProjectFinder.defaultRoots ? nil : paths)
        case "backup":
            switch args.positional() {
            case "on": return .backup(true)
            case "off": return .backup(false)
            default: throw Failure(message: "akit config set backup on|off.")
            }
        default:
            throw Failure(message: "Set what? akit config set brain|project-roots|backup ….")
        }
    }

    static func configShown(env: HarnessEnvironment, projectRoots: [URL]) throws -> ConfigShown {
        let saved = try AKitConfig.load(env: env)
        let roots = projectRoots.map { FileWalk.tilde($0, home: env.homeDirectory) }
        let rootsSource: AKitConfig.Source
        if env.variables["AKIT_PROJECTS_ROOT"].map({ !$0.isEmpty }) == true {
            rootsSource = .environment
        } else if saved.projectRoots.map({ !$0.isEmpty }) == true {
            rootsSource = .config
        } else {
            // What main.swift fell back to: the app's old setting, or the defaults.
            rootsSource = roots == ProjectFinder.defaultRoots ? .defaults : .app
        }
        return ConfigShown(file: FileWalk.tilde(AKitConfig.file(env: env), home: env.homeDirectory),
                           brain: saved.brain ?? Brain.defaultPath, brainSource: saved.brain == nil ? "defaults" : "config",
                           projectRoots: roots, projectRootsSource: rootsSource.rawValue,
                           backup: BrainBackup.isEnabled(home: env.homeDirectory))
    }

    private static func configText(_ shown: ConfigShown) -> String {
        let rootsFrom = [AKitConfig.Source.environment.rawValue: " (AKIT_PROJECTS_ROOT, this run only)",
                         AKitConfig.Source.app.rawValue: " (the app's setting; saved in the config once the app or akit config set changes it)",
                         AKitConfig.Source.defaults.rawValue: " (default)"][shown.projectRootsSource] ?? ""
        return """
            \(shown.file)
            brain: \(shown.brain)\(shown.brainSource == "defaults" ? " (default)" : "")
            project-roots: \(shown.projectRoots.joined(separator: ", "))\(rootsFrom)
            backup: \(shown.backup ? "on" : "off")
            """
    }

    private static func applyConfig(_ change: ConfigChange, yes: Bool, env: HarnessEnvironment, out: (String) -> Void) throws -> Int32 {
        let saved = try AKitConfig.load(env: env)
        let (key, old, new): (String, String, String)
        switch change {
        case .brain(let brain):
            (key, old, new) = ("brain", saved.brain ?? Brain.defaultPath, brain ?? Brain.defaultPath)
        case .projectRoots(let roots):
            (key, old, new) = ("project-roots", (saved.projectRoots ?? ProjectFinder.defaultRoots).joined(separator: ", "),
                               (roots ?? ProjectFinder.defaultRoots).joined(separator: ", "))
        case .backup(let on):
            (key, old, new) = ("backup", BrainBackup.isEnabled(home: env.homeDirectory) ? "on" : "off", on ? "on" : "off")
        }
        guard old != new || savedDiffers(change, saved) else {
            out("\(key) is already \(new).")
            return 0
        }
        out("\(key): \(old) → \(new)")
        if case .brain(let brain) = change, Brain.load(from: env.expand(brain ?? Brain.defaultPath)) == nil {
            out("There is no brain in \(brain ?? Brain.defaultPath) yet: akit init creates one there.")
        }
        guard yes else {
            out("Run again with --yes to do it.")
            return 0
        }
        switch change {
        case .brain(let brain): try AKitConfig.update(env: env) { $0.brain = brain }
        case .projectRoots(let roots): try AKitConfig.update(env: env) { $0.projectRoots = roots }
        case .backup(let on): try BrainBackup.setEnabled(on, home: env.homeDirectory)
        }
        out("Saved. The app uses it from its next start.")
        return 0
    }

    /// A value spelled like its default is still a saved value: setting the default removes it.
    private static func savedDiffers(_ change: ConfigChange, _ saved: AKitConfig) -> Bool {
        switch change {
        case .brain(let brain): saved.brain != brain
        case .projectRoots(let roots): saved.projectRoots != roots
        case .backup: false
        }
    }
}
