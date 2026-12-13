import AKitCommandLine
import AKitFoundation
import AKitMCP
import AKitModel
import Foundation
import Testing

/// `--json` on the commands an agent reads state with, and its refusal where a command has no
/// JSON form (docs/design/agent-first.md), in a temporary fake home.
struct JSONOutputCLITests {
    let home: URL
    let fm = FileManager.default
    let secrets = MemorySecretStore()

    init() throws {
        home = fm.temporaryDirectory.appending(path: "akit-cli-json-\(UUID().uuidString)")
        try fm.createDirectory(at: home.appending(path: ".agents/skills/tdd"), withIntermediateDirectories: true)
        try Data("---\nname: tdd\ndescription: Tests first\n---\n".utf8).write(to: home.appending(path: ".agents/skills/tdd/SKILL.md"))
        try fm.createDirectory(at: home.appending(path: ".claude"), withIntermediateDirectories: true)
        try fm.createSymbolicLink(at: home.appending(path: ".claude/skills"), withDestinationURL: home.appending(path: ".agents/skills"))
        try Data("{\n  \"model\": \"opus\"\n}\n".utf8).write(to: home.appending(path: ".claude/settings.json"))
        try Data(#"{"mcpServers": {"github": {"type": "http", "url": "https://api.example.com/mcp"}}, "projects": {}}"#.utf8)
            .write(to: home.appending(path: ".claude.json"))
        try fm.createDirectory(at: home.appending(path: ".pi/agent"), withIntermediateDirectories: true)
        try Data(#"{"mcpServers": {"search": {"command": "search-mcp", "env": {"API_KEY": "${SEARCH_KEY}"}, "exposure": "direct"}}}"#.utf8)
            .write(to: home.appending(path: ".pi/agent/mcp.json"))
        try fm.createDirectory(at: project, withIntermediateDirectories: true)
    }

    var env: HarnessEnvironment {
        HarnessEnvironment(homeDirectory: home, variables: [
            "HOME": home.path, "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_AUTHOR_NAME": "Test", "GIT_AUTHOR_EMAIL": "test@example.com",
            "GIT_COMMITTER_NAME": "Test", "GIT_COMMITTER_EMAIL": "test@example.com",
        ], executableSearchPaths: [URL(filePath: "/usr/bin")])
    }

    var project: URL { home.appending(path: "Projects/app") }

    func akit(_ arguments: String...) async -> (code: Int32, out: String, err: String) {
        var out: [String] = [], err: [String] = []
        let code = await AKitCLI.run(arguments, env: env, cwd: project, projectsRoot: home.appending(path: "Projects"),
                                     out: { out.append($0) }, err: { err.append($0) }, secrets: secrets)
        return (code, out.joined(separator: "\n"), err.joined(separator: "\n"))
    }

    func object(_ text: String) throws -> [String: Any] {
        try #require(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any], "\(text)")
    }

    func array(_ text: String) throws -> [[String: Any]] {
        try #require(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [[String: Any]], "\(text)")
    }

    @Test func commandsWithoutJSONRefuseTheFlag() async throws {
        let commands: [[String]] = [
            ["skills", "set", "tdd", "--harness", "pi", "--state", "off"], ["skills"],
            ["mcp", "set", "github", "--harness", "claude", "--off", "everywhere"], ["mcp", "connectors", "off"], ["mcp", "check"],
            ["worktrees", "sync"], ["instructions", "remove", "AGENTS.md", "--line", "1"], ["insights", "install"],
            ["remove", "skill", "tdd"], ["machine"], ["setup"], ["init"], ["check"], ["sync"], ["apply"],
            ["lab", "cancel", "run-1"], ["lab", "policy", "limit", "5"], ["analysis", "mode", "rename", "a", "b"], ["flow", "export", "x"],
        ]
        for command in commands {
            var out: [String] = [], err: [String] = []
            let code = await AKitCLI.run(command + ["--json"], env: env, cwd: project, projectsRoot: home.appending(path: "Projects"),
                                         out: { out.append($0) }, err: { err.append($0) }, secrets: secrets)
            let joined = command.joined(separator: " ")
            #expect(code == 2 && err.joined().contains("--json"), "akit \(joined) --json: \(code) \(err) \(out)")
        }
        #expect(!fm.fileExists(atPath: home.appending(path: ".akit/registry").path), "akit init --json ran")
    }

    @Test func skillsStateGivesEachHarnessSwitch() async throws {
        #expect(await akit("skills", "set", "tdd", "--harness", "claude", "--state", "manual", "--yes").code == 0)
        let result = await akit("skills", "state", "tdd", "--json")
        #expect(result.code == 0, "\(result.err)")
        let skills = try array(result.out)
        #expect(skills.count == 1 && skills[0]["name"] as? String == "tdd")
        #expect(skills[0]["file"] as? String == "~/.claude/skills/tdd/SKILL.md")
        let harnesses = try #require(skills[0]["harnesses"] as? [String: [String: Any]])
        #expect(harnesses["claude-code"]?["state"] as? String == "manual")
        #expect(harnesses["claude-code"]?["name"] as? String == "tdd")
    }

    @Test func mcpStateGivesSwitchesVariablesAndTheLastCheck() async throws {
        try secrets.save("not-for-agents", for: "SEARCH_KEY")
        let checkedAt = Date(timeIntervalSince1970: 1_800_000_000)
        try MCPCheckStore.save([MCPCheckResult(harness: .pi, name: "search", folder: home.standardizedFileURL.path, state: .missingVariables,
                                               missingVariables: ["SEARCH_KEY"], checkedAt: checkedAt)], home: home)
        #expect(await akit("mcp", "set", "github", "--harness", "claude", "--off", "everywhere", "--yes").code == 0)

        let result = await akit("mcp", "state", "--json")
        #expect(result.code == 0, "\(result.err)")
        #expect(!result.out.contains("not-for-agents"))
        let state = try object(result.out)
        #expect(state["connectorsOff"] as? Bool == false)
        let servers = try #require(state["servers"] as? [[String: Any]])
        let github = try #require(servers.first { $0["name"] as? String == "github" })
        let claude = try #require((github["harnesses"] as? [String: [String: Any]])?["claude-code"])
        #expect(claude["offEverywhere"] as? Bool == true)
        let search = try #require(servers.first { $0["name"] as? String == "search" })
        #expect(search["file"] as? String == "~/.pi/agent/mcp.json")
        #expect((search["harnesses"] as? [String: [String: Any]])?["pi"]?["exposure"] as? String == "direct")
        let variables = try #require(search["variables"] as? [[String: Any]])
        #expect(variables.count == 1 && variables[0]["name"] as? String == "SEARCH_KEY" && variables[0]["inKeychain"] as? Bool == true)
        let checks = try #require(search["checks"] as? [[String: Any]])
        #expect(checks.count == 1 && checks[0]["state"] as? String == "missingVariables" && checks[0]["folder"] as? String == "~")
        #expect(checks.first?["checkedAt"] as? String == "2027-01-15T08:00:00Z")
    }

    @Test func doctorJSONSaysWhatTheTextSays() async throws {
        let text = await akit("doctor")
        let result = await akit("doctor", "--json")
        #expect(result.code == 0, "\(result.err)")
        let report = try object(result.out)
        let sections = try #require(report["sections"] as? [[String: Any]])
        #expect(sections.first?["title"] as? String == "AKit")
        #expect(sections.map { $0["title"] as? String }.contains("Brain"))
        let problems = text.out.split(separator: "\n").filter { $0.hasPrefix("!") }.count
        #expect(problems > 0 && report["problems"] as? Int == problems)
    }

    @Test func instructionsJSONListsTheFilesInOrder() async throws {
        try Data("# Rules\n\nBe brief.\n".utf8).write(to: home.appending(path: ".claude/CLAUDE.md"))
        try Data("# Project\n\nUse make.\n".utf8).write(to: project.appending(path: "CLAUDE.md"))
        let result = await akit("instructions", "--harness", "claude", "--json")
        #expect(result.code == 0, "\(result.err)")
        let views = try array(result.out)
        #expect(views.count == 1 && views[0]["harness"] as? String == "claude-code" && views[0]["project"] as? String == "~/Projects/app")
        let entries = try #require(views[0]["entries"] as? [[String: Any]])
        #expect(entries.map { $0["file"] as? String } == ["~/.claude/CLAUDE.md", "~/Projects/app/CLAUDE.md"])
        #expect(entries.map { $0["level"] as? String } == ["global", "project"])
        #expect(entries.allSatisfy { $0["status"] as? String == "loaded" })
    }

    @Test func planAndWorktreesJSON() async throws {
        #expect(await akit("init").code == 0)
        let plan = await akit("plan", project.path, "--json")
        #expect(plan.code == 0, "\(plan.err)")
        let parsed = try object(plan.out)
        #expect(parsed["project"] as? String == project.path && parsed["canApply"] as? Bool == true)
        #expect(parsed["changes"] is [[String: Any]] && parsed["store"] as? String == "brain")

        for args in [["init", "-q", "-b", "main"], ["commit", "-q", "--allow-empty", "-m", "init"]] {
            let done = try #require(await ProcessRunner.run(URL(filePath: "/usr/bin/git"), arguments: args, directory: project,
                                                             environment: env.variables, timeout: 20))
            #expect(done.succeeded, "\(done.output)")
        }
        let trees = await akit("worktrees", project.path, "--json")
        #expect(trees.code == 0, "\(trees.err)")
        let status = try object(trees.out)
        #expect(status["worktrees"] as? [Any] != nil && status["needsSync"] as? Bool == false)
    }
}
