// `akit` command line: see AKitCLI.usage. All logic lives in the AKit modules
// (docs/design/architecture.md).
import AKitBrain
import AKitCommandLine
import AKitFoundation
import AKitHarnesses
import AKitInsights
import Foundation

// Session hooks: first and alone, so a session start pays only for one appended line
// (no harness detection, no warnings, no output), and always exit 0.
if CommandLine.arguments.count > 1, CommandLine.arguments[1] == "record-session" {
    RecordSession.main(arguments: Array(CommandLine.arguments.dropFirst(2)))
    exit(0)
}
// The Pi extension's rating: also first, and it reports back (exit 0 = saved).
if CommandLine.arguments.count > 1, CommandLine.arguments[1] == "rate" {
    exit(RateRun.main(arguments: Array(CommandLine.arguments.dropFirst(2))))
}
// The Pi extension's live loop check after each run: also first, read only.
if CommandLine.arguments.count > 1, CommandLine.arguments[1] == "loop-check" {
    exit(LoopCheck.main(arguments: Array(CommandLine.arguments.dropFirst(2))))
}
// The compaction hooks (the Claude plugin, the Pi extension): also first; they print the note for the agent.
if CommandLine.arguments.count > 1, ["compact-save", "compact-note"].contains(CommandLine.arguments[1]) {
    exit(CompactLink.main(save: CommandLine.arguments[1] == "compact-save", arguments: Array(CommandLine.arguments.dropFirst(2))))
}
if getuid() == 0 {
    FileHandle.standardError.write(Data("akit: don't run akit with sudo; it works in your own home folder.\n".utf8))
    exit(2)
}
let env = HarnessEnvironment.current
// The project folders of ~/.akit/config.json, the same as the app's, so a project gets the same id
// in both; AKIT_PROJECTS_ROOT overrides them. The app's setting from before config.json counts for
// one release (agent-first.md, step 1).
let appDefaults = UserDefaults(suiteName: "dev.ussov.akit")
let folders = Result {
    try AKitConfig.projectRoots(env: env, app: appDefaults?.stringArray(forKey: "projectRoots"), defaults: ProjectFinder.defaultRoots)
}
// The Pi skill modes extension's ask before each run: before the harness detection, read only. A hook,
// so a config.json it can't read leaves it with the default folders instead of failing the run.
if CommandLine.arguments.count > 2, CommandLine.arguments[1] == "skills", CommandLine.arguments[2] == "resolve" {
    let projectsRoot = env.expand((try? folders.get().roots[0]) ?? ProjectFinder.defaultRoots[0])
    exit(AKitCLI.skillsResolve(Array(CommandLine.arguments.dropFirst(3)), env: env, projectsRoot: projectsRoot,
                               input: { (try? FileHandle.standardInput.readToEnd()) ?? Data() },
                               out: { print($0) }, err: { FileHandle.standardError.write(Data(($0 + "\n").utf8)) }))
}
let projectRoots: [URL]
do {
    projectRoots = try folders.get().roots.map(env.expand)
} catch {
    FileHandle.standardError.write(Data("akit: \(error.localizedDescription)\n".utf8))
    exit(2)
}
let installed = HarnessCatalog.detectAll(in: env).compactMap { ProjectAnswers.target(for: $0.id) }
let preferences = Onboarding.Preferences(
    projectsRoot: { (try? folders.get()).flatMap { $0.source == .defaults ? nil : $0.roots[0] } },
    setProjectsRoot: { folder in
        do {
            try AKitConfig.update(env: env) { $0.projectRoots = [folder] }
        } catch {
            FileHandle.standardError.write(Data("akit: \(error.localizedDescription)\n".utf8))
        }
    })
// Questions only when a person is typing (not in scripts or CI).
let ask: ((String) -> String?)? = isatty(0) != 0 ? { question in
    print(question, terminator: " ")
    fflush(stdout)
    return readLine()
} : nil
let code = await AKitCLI.run(Array(CommandLine.arguments.dropFirst()), env: env,
                             cwd: URL(filePath: FileManager.default.currentDirectoryPath, directoryHint: .isDirectory),
                             projectRoots: projectRoots,
                             installedTargets: installed,
                             out: { print($0) },
                             err: { FileHandle.standardError.write(Data(($0 + "\n").utf8)) },
                             ask: ask, preferences: preferences,
                             // Read only by the commands that take stdin (kb propose --stdin, translate -).
                             input: { (try? FileHandle.standardInput.readToEnd()) ?? Data() })
exit(code)
