import AKitBrain
import AKitFoundation
import AKitKnowledge
import AKitLab
import Foundation
import Testing
@testable import AKitCommandLine

/// `akit config`, `akit lab settings` and `akit lab policy scrub` in a temporary fake home
/// (agent-first.md, step 1).
struct ConfigCLITests {
    let home: URL
    let fm = FileManager.default

    init() throws {
        home = fm.temporaryDirectory.appending(path: "akit-config-cli-\(UUID().uuidString)")
        try fm.createDirectory(at: home.appending(path: ".claude"), withIntermediateDirectories: true)
    }

    var env: HarnessEnvironment {
        HarnessEnvironment(homeDirectory: home, variables: [
            "HOME": home.path, "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_AUTHOR_NAME": "Test", "GIT_AUTHOR_EMAIL": "test@example.com",
            "GIT_COMMITTER_NAME": "Test", "GIT_COMMITTER_EMAIL": "test@example.com",
        ], executableSearchPaths: [URL(filePath: "/usr/bin")])
    }

    /// Runs `akit` as main.swift does: the project folders come from the config first.
    func akit(_ arguments: String...) async -> (code: Int32, out: String, err: String) {
        var out: [String] = [], err: [String] = []
        let roots: [URL]
        do {
            roots = try AKitConfig.projectRoots(env: env, app: nil, defaults: ["~/Projects"]).roots.map(env.expand)
        } catch {
            return (2, "", error.localizedDescription)
        }
        let code = await AKitCLI.run(arguments, env: env, cwd: home, projectRoots: roots,
                                     out: { out.append($0) }, err: { err.append($0) })
        return (code, out.joined(separator: "\n"), err.joined(separator: "\n"))
    }

    func skill(_ name: String, inProject project: String) throws {
        let folder = home.appending(path: "\(project)/.claude/skills/\(name)")
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("---\nname: \(name)\ndescription: A skill\n---\n".utf8).write(to: folder.appending(path: "SKILL.md"))
    }

    var configText: String? { try? String(contentsOf: AKitConfig.file(env: env), encoding: .utf8) }

    @Test func setBrainShowsTheChangeThenSavesItAndTheCommandsUseIt() async throws {
        let work = home.appending(path: "brains/work")
        try fm.createDirectory(at: work, withIntermediateDirectories: true)
        #expect(await akit("init", "--brain", work.path).code == 0)
        #expect(await akit("layers").code != 0)  // no brain at the default yet

        let preview = await akit("config", "set", "brain", "~/brains/work")
        #expect(preview.code == 0)
        #expect(preview.out.contains("brain: ~/.akit/registry → ~/brains/work") && preview.out.contains("Run again with --yes"))
        #expect(configText == nil)

        let saved = await akit("config", "set", "brain", "~/brains/work", "--yes")
        #expect(saved.code == 0 && saved.out.contains("Saved."))
        #expect(await akit("layers", "--json").out.contains("\"core\""))
        let shown = await akit("config", "--json")
        let decoded = try JSONSerialization.jsonObject(with: Data(shown.out.utf8)) as? [String: Any]
        #expect(decoded?["brain"] as? String == "~/brains/work" && decoded?["brainSource"] as? String == "config")

        #expect(await akit("config", "reset", "brain", "--yes").code == 0)
        #expect(configText.map { !$0.contains("brain") } == true)
        #expect(await akit("layers").code != 0)
    }

    /// What Settings → Brain repo → Choose… writes (`AppModel.saveConfig`): the command follows it.
    @Test func aBrainTheAppChoseIsTheCommandsBrain() async throws {
        let work = home.appending(path: "brains/work")
        try fm.createDirectory(at: work, withIntermediateDirectories: true)
        #expect(await akit("init", "--brain", work.path).code == 0)
        try AKitConfig.update(env: env) { $0.brain = "~/brains/work" }
        #expect(await akit("layers", "--json").out.contains("\"core\""))
    }

    /// A knowledge base inside the configured brain would reach its remote: refused as in the default one.
    @Test func aKnowledgeBaseIsRefusedInsideTheConfiguredBrain() async throws {
        try fm.createDirectory(at: home.appending(path: "brains/work"), withIntermediateDirectories: true)
        try AKitConfig.update(env: env) { $0.brain = "~/brains/work" }
        let refused = await akit("kb", "init", "--base", "~/brains/work/notes")
        #expect(refused.code != 0 && refused.err.contains("inside the brain"))
    }

    @Test func twoProjectFoldersAreBothScanned() async throws {
        try skill("beta-skill", inProject: "Projects/beta")
        try skill("alpha-skill", inProject: "Work/alpha")
        let before = await akit("skills", "state", "--json")
        #expect(before.out.contains("beta-skill") && !before.out.contains("alpha-skill"))

        #expect(await akit("config", "set", "project-roots", "~/Work", "~/Projects", "--yes").code == 0)
        let after = await akit("skills", "state", "--json")
        #expect(after.out.contains("beta-skill") && after.out.contains("alpha-skill"))
        #expect(await akit("config").out.contains("project-roots: ~/Work, ~/Projects\n"))

        let same = await akit("config", "set", "project-roots", "~/Work", "~/Projects")
        #expect(same.out.contains("project-roots is already ~/Work, ~/Projects."))
        #expect(await akit("config", "set", "project-roots", "~/Projects", "--yes").code == 0)
        #expect(configText.map { !$0.contains("projectRoots") } == true)  // the default isn't saved
    }

    @Test func backupAndRefusals() async throws {
        #expect(await akit("config").out.contains("backup: on"))
        #expect(await akit("config", "set", "backup", "off", "--yes").code == 0)
        #expect(!BrainBackup.isEnabled(home: home))
        #expect(await akit("config").out.contains("backup: off"))

        #expect(await akit("config", "set", "brain", "~/nowhere").err.contains("~/nowhere is not a folder."))
        #expect(await akit("config", "--yes").code != 0)
        #expect(await akit("config", "set", "backup", "on", "--json").code != 0)
        #expect(await akit("config", "reset", "backup").err.contains("Reset what?"))
        #expect(await akit("config", "set", "brain").err.contains("Which folder?"))
    }

    /// The brain lookup reads the config too: a broken file stops a command instead of quietly using the default brain.
    @Test func anUnreadableConfigStopsTheCommand() async throws {
        try fm.createDirectory(at: home.appending(path: ".akit"), withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: AKitConfig.file(env: env))
        var err: [String] = []
        let code = await AKitCLI.run(["layers"], env: env, cwd: home, projectRoots: [home.appending(path: "Projects")],
                                     out: { _ in }, err: { err.append($0) })
        #expect(code != 0 && err.joined().contains("~/.akit/config.json can't be read"))
        #expect(await akit("config", "set", "backup", "off", "--yes").err.contains("can't be read"))
        #expect(configText == "not json")
    }

    @Test func labSettingsLanguage() async throws {
        let preview = await akit("lab", "settings", "language", "ru")
        #expect(preview.out.contains("Review language: en → ru") && preview.out.contains("Run again with --yes"))
        #expect(LabSettings.load(env: env).reportLanguage == .english)
        #expect(await akit("lab", "settings", "language", "ru", "--yes").code == 0)
        #expect(LabSettings.load(env: env).reportLanguage == .russian)
        #expect(await akit("lab", "settings", "--json").out.contains(#""reportLanguage" : "ru""#))
        #expect(await akit("lab", "settings", "language", "xx").err.contains("one of en"))
        #expect(await akit("lab", "settings", "language", "ru", "--json").code != 0)
    }

    @Test func scrubOnlyWidens() async throws {
        let preview = await akit("lab", "policy", "scrub", "host", "add", #"[a-z0-9.-]+\.corp\.example\.com"#)
        #expect(preview.out.contains("Scrub: add host pattern") && preview.out.contains("Run again with --yes"))
        #expect(LabSettings.load(env: env).scrub.hosts.isEmpty)
        #expect(await akit("lab", "policy", "scrub", "host", "add", #"[a-z0-9.-]+\.corp\.example\.com"#, "--yes").code == 0)
        #expect(await akit("lab", "policy", "scrub", "pattern", "add", "TICKET-[0-9]+", "--yes").code == 0)
        let settings = LabSettings.load(env: env).scrub
        #expect(settings.hosts == [#"[a-z0-9.-]+\.corp\.example\.com"#] && settings.extra == ["TICKET-[0-9]+"])
        #expect(await akit("lab", "policy", "scrub").out.contains("TICKET-[0-9]+"))
        #expect(await akit("lab", "policy", "scrub", "pattern", "add", "TICKET-[0-9]+").out.contains("Already"))
        #expect(await akit("lab", "policy", "scrub", "emails", "mask").out.contains("Already masking e-mails."))

        #expect(await akit("lab", "policy", "scrub", "host", "remove", "x").err.contains("is for a person"))
        #expect(await akit("lab", "policy", "scrub", "emails", "keep").err.contains("is for a person"))
        #expect(await akit("lab", "policy", "scrub", "pattern", "add", "(").err.contains("is not a regular expression"))
    }
}
