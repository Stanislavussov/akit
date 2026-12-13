import AKitDoctor
import AKitFoundation
import AKitHarnesses
import AKitMCP
import AKitModel
import AKitProjectSetup
import AKitSkills
import Foundation

/// `akit mcp state`, `akit mcp set`, `akit mcp connectors`: MCP servers off without deleting them,
/// in each harness's own setting (docs/design/harness-support.md, "MCP switches").
extension AKitCLI {
    static let mcpUsage = "Use: akit mcp state [NAME] [--json] | akit mcp set NAME --harness claude|pi (--off everywhere | --off project --project PATH... | --on [--project PATH...]) [--yes]"
        + " | akit mcp set NAME --harness pi --exposure direct|deferred|codemode|hidden [--project PATH] [--yes]"
        + " | akit mcp login NAME --harness claude|pi [--project PATH] [--yes]"
        + " | akit mcp connectors on|off [--yes] | akit mcp check [NAME] [--harness claude|pi] [--project PATH] | akit mcp approve NAME --project PATH [--yes]"

    static func mcp(_ args: inout Arguments, yes: Bool, json: Bool, includeUnmanaged: Bool, env: HarnessEnvironment, cwd: URL, projectsRoot: URL,
                    secrets: any SecretStore, out: (String) -> Void, err: (String) -> Void) async throws -> Int32 {
        let subcommand = args.positional()
        let harnessName = args.value("--harness"), offMode = args.value("--off"), turnOn = args.flag("--on")
        let exposure = args.value("--exposure")
        let projectPaths = args.values("--project")
        let name = args.positional()
        try args.finish()
        if json, subcommand != "state" { throw Failure(message: "--json goes only with akit mcp state.") }
        let installations = HarnessCatalog.detectAll(in: env)
        let projects = SkillScanner.projects(installations: installations, extraProjects: ProjectFinder.projects(inRoots: [projectsRoot]), in: env)
            + projectPaths.map { resolve($0, cwd: cwd, env: env) }
        let servers = MCPScanner.scan(installations: installations, projects: projects, in: env).servers
            .filter { server in MCPSwitches.harnesses.contains { server.usedBy.contains($0) } }

        if exposure != nil, subcommand != "set" { throw Failure(message: mcpUsage) }
        switch subcommand {
        case "login":
            // The harness's own OAuth sign-in (`MCPApprove.signIn`, the same as MCP Servers →
            // Connection → Sign In…): it opens the browser and keeps the credentials.
            guard let name, let harnessName, offMode == nil, !turnOn, projectPaths.count <= 1, !includeUnmanaged else {
                throw Failure(message: "Use: akit mcp login NAME --harness claude|pi [--project PATH] [--yes]")
            }
            let harness: HarnessID
            switch harnessName {
            case "claude", "claude-code": harness = .claudeCode
            case "pi": harness = .pi
            default: throw Failure(message: "--harness is claude or pi.")
            }
            guard servers.contains(where: { $0.name == name && $0.usedBy.contains(harness) }) else {
                throw Failure(message: "No MCP server named \(name) that \(harness.displayName) uses.")
            }
            let folder = projectPaths.first.map { resolve($0, cwd: cwd, env: env) } ?? env.homeDirectory
            let program = harness == .pi ? "pi" : "claude"
            let shown = "\(program) mcp login \(name)" + (harness == .pi ? " --timeout 300" : "")
                + " (in \(folder.standardizedFileURL.path == env.homeDirectory.standardizedFileURL.path ? "~" : FileWalk.tilde(folder, home: env.homeDirectory)))"
            guard yes else {
                out("Runs: \(shown)\nRun again with --yes to do it.")
                return 0
            }
            if let failure = await MCPApprove.signIn(name, harness: harness, folder: folder, in: env, timeout: 300) {
                out("Ran: \(shown)\n\(failure)")
                return 1
            }
            out("Ran: \(shown)\nSigned in. akit mcp check \(name) --harness \(harnessName) checks the connection.")
            return 0
        case "state":
            if harnessName != nil || offMode != nil || turnOn || !projectPaths.isEmpty || yes || includeUnmanaged { throw Failure(message: mcpUsage) }
            let shown = name.map { name in servers.filter { $0.name == name } } ?? servers
            if let name, shown.isEmpty { throw Failure(message: "No MCP server named \(name) that Claude Code or Pi uses.") }
            out(json ? mcpStatesJSON(shown, projects: projects, secrets: secrets, env: env)
                : mcpStatesText(shown, projects: projects, details: name != nil, env: env))
            return 0
        case "connectors":
            guard harnessName == nil, offMode == nil, !turnOn, projectPaths.isEmpty, !includeUnmanaged, let name, name == "on" || name == "off" else {
                throw Failure(message: mcpUsage)
            }
            let plan: MCPSwitches.Plan
            do { plan = try MCPSwitches.connectorsPlan(off: name == "off", in: env) } catch { throw Failure(message: error.message) }
            return try runMCPPlan(plan, yes: yes, env: env, out: out)
        case "check":
            if offMode != nil || turnOn || yes || includeUnmanaged || projectPaths.count > 1 { throw Failure(message: mcpUsage) }
            return try await mcpCheck(name, harnessName: harnessName, context: projectPaths.first.map { resolve($0, cwd: cwd, env: env) },
                                      servers: servers, env: env, out: out)
        case "approve":
            guard let name, harnessName == nil, offMode == nil, !turnOn, !includeUnmanaged, projectPaths.count == 1 else {
                throw Failure(message: mcpUsage)
            }
            return try mcpApprove(name, project: resolve(projectPaths[0], cwd: cwd, env: env), yes: yes, env: env, out: out)
        case "set":
            break
        default:
            throw Failure(message: mcpUsage)
        }

        if let exposure {
            guard let name, harnessName == "pi", offMode == nil, !turnOn, !includeUnmanaged, projectPaths.count <= 1 else {
                throw Failure(message: "Use: akit mcp set NAME --harness pi --exposure direct|deferred|codemode|hidden [--project PATH] [--yes]")
            }
            // The entry in the project's own .pi/mcp.json with --project, else the global one.
            let project = projectPaths.first.map { MCPSwitches.piProject(resolve($0, cwd: cwd, env: env)).standardizedFileURL.path }
            let global = HarnessCatalog.configRoot(of: .pi, in: env)?.appending(path: "mcp.json").standardizedFileURL.path
            guard let server = servers.first(where: { $0.name == name && $0.usedBy.contains(.pi)
                && $0.file.standardizedFileURL.path == (project ?? global) }) else {
                throw Failure(message: "No MCP server named \(name) in \(project.map { FileWalk.tilde(URL(filePath: $0), home: env.homeDirectory) } ?? "~/.pi/agent/mcp.json").")
            }
            let plan: MCPSwitches.Plan
            do { plan = try MCPSwitches.exposurePlan(server, exposure: exposure, in: env) } catch { throw Failure(message: error.message) }
            return try runMCPPlan(plan, yes: yes, env: env, out: out)
        }
        guard let name, let harnessName, (offMode != nil) != turnOn else { throw Failure(message: mcpUsage) }
        let harness: HarnessID
        switch harnessName {
        case "claude", "claude-code": harness = .claudeCode
        case "pi": harness = .pi
        default: throw Failure(message: "--harness is claude or pi.")
        }
        let folders = projectPaths.map { resolve($0, cwd: cwd, env: env) }
        if includeUnmanaged, !turnOn { throw Failure(message: "--include-unmanaged goes with --on.") }
        let target: MCPProjectSwitch.Target
        switch (offMode, turnOn) {
        case ("everywhere"?, false):
            if !folders.isEmpty { throw Failure(message: "--off everywhere takes no --project.") }
            target = .everywhere
        case ("project"?, false):
            if folders.isEmpty { throw Failure(message: "--off project needs --project PATH (one or more).") }
            target = .projects(folders)
        case (nil, true):
            target = folders.isEmpty ? .all : .projects(folders)
        default:
            throw Failure(message: "--off is everywhere or project.")
        }
        let families = folders.map { MCPProjectSwitch.family(of: $0, env: env) }

        // The entry the change is for: a project's own server when the project is named, else the user-level one.
        let candidates = servers.filter { $0.name == name && MCPSwitches.options(for: $0, harness: harness, in: env) != nil }
        guard !candidates.isEmpty else { throw Failure(message: "No MCP server named \(name) that \(harness.displayName) uses.") }
        let usable = candidates.filter { MCPSwitches.options(for: $0, harness: harness, in: env)?.unavailable == nil }
        guard !usable.isEmpty else {
            throw Failure(message: MCPSwitches.options(for: candidates[0], harness: harness, in: env)?.unavailable ?? "No switch for \(name).")
        }
        let mains = Set(families.map(\.main.path))
        let own = usable.filter { server in MCPSwitches.options(for: server, harness: harness, in: env)?.ownProject.map { mains.contains($0.standardizedFileURL.path) } == true }
        let shared = usable.filter { MCPSwitches.options(for: $0, harness: harness, in: env)?.ownProject == nil }
        guard let server = own.first ?? shared.first ?? (usable.count == 1 ? usable.first : nil) else {
            let places = usable.map { FileWalk.tilde($0.file, home: env.homeDirectory) }.joined(separator: ", ")
            throw Failure(message: "Several servers named \(name): \(places). Name the project with --project PATH.")
        }
        let plan: MCPSwitches.Plan
        do {
            plan = try MCPProjectSwitch.plan(server, harness: harness, off: !turnOn, target: target, includeUnmanaged: includeUnmanaged,
                                             known: projects, in: env)
        } catch {
            throw Failure(message: error.message)
        }
        return try runMCPPlan(plan, yes: yes, env: env, out: out)
    }

    /// What `pi` will run; with `--yes` runs it and reports how it ended (exit 1 when it failed).
    static func runPiAction(_ action: PiCommands.Action, yes: Bool, env: HarnessEnvironment, out: (String) -> Void) async -> Int32 {
        let shown = action.shown(home: env.homeDirectory)
        guard yes else {
            out("Runs: \(shown)\nRun again with --yes to do it.")
            return 0
        }
        let outcome = await PiCommands.run(action, env: env)
        out("Ran: \(shown)\n" + (outcome.output.isEmpty ? "" : outcome.output + "\n") + (outcome.succeeded ? "Done." : "Pi reported a failure."))
        return outcome.succeeded ? 0 : 1
    }

    /// `akit mcp check`: asks Claude Code and Pi whether the servers connect, prints one line
    /// per server and harness, saves the results for the app.
    static func mcpCheck(_ name: String?, harnessName: String?, context: URL?, servers: [MCPServer], env: HarnessEnvironment,
                         out: (String) -> Void) async throws -> Int32 {
        let harness: HarnessID?
        switch harnessName {
        case nil: harness = nil
        case "claude", "claude-code": harness = .claudeCode
        case "pi": harness = .pi
        default: throw Failure(message: "--harness is claude or pi.")
        }
        let chosen = servers.filter { name == nil || $0.name == name }
        let requests = MCPCheck.requests(for: chosen, harness: harness, context: context, home: env.homeDirectory)
        if let name, requests.isEmpty {
            throw Failure(message: "No MCP server named \(name) that \(harness?.displayName ?? "Claude Code or Pi") uses.")
        }
        let asked = Set(requests.flatMap { request in request.names.map { MCPCheckResult.key(harness: request.harness.rawValue, name: $0,
                                                                                               folder: request.folder.standardizedFileURL.path) } })
        let results = await MCPCheck.run(requests, in: env)
        try? MCPCheckStore.save(results, home: env.homeDirectory)
        let shown = results.filter { asked.contains($0.id) }
        out(mcpCheckText(shown, home: env.homeDirectory))
        return shown.contains { $0.state.isProblem } ? 1 : 0
    }

    /// `akit mcp approve`: Claude Code's approval of a project's `.mcp.json` server, the one key
    /// of `.claude/settings.local.json` (shown alone; --yes writes it after a backup).
    static func mcpApprove(_ name: String, project: URL, yes: Bool, env: HarnessEnvironment, out: (String) -> Void) throws -> Int32 {
        let plan: MCPApprove.Plan
        do { plan = try MCPApprove.plan(name, project: project, env: env) } catch { throw Failure(message: error.message) }
        var lines = ["Approve \(name) for Claude Code in \(FileWalk.tilde(project, home: env.homeDirectory)).",
                     "\(plan.change.creates ? "Creates" : "Changes") \(FileWalk.tilde(plan.change.file, home: env.homeDirectory)):"]
        lines += TextDiff.unified(plan.change.diff)
        lines += plan.notes
        guard yes else {
            out((lines + ["Run again with --yes to do it."]).joined(separator: "\n"))
            return 0
        }
        let backup: URL?
        do { backup = try MCPApprove.apply(plan, home: env.homeDirectory) } catch { throw Failure(message: error.message) }
        lines.append("Done." + (backup.map { " Backup: \(FileWalk.tilde($0, home: env.homeDirectory))." } ?? ""))
        out(lines.joined(separator: "\n"))
        return 0
    }

    static func mcpCheckText(_ results: [MCPCheckResult], home: URL) -> String {
        var lines: [String] = []
        for result in results.sorted(by: { ($0.name, $0.harness, $0.folder) < ($1.name, $1.harness, $1.folder) }) {
            let folder = result.folder == home.standardizedFileURL.path ? "~" : FileWalk.tilde(URL(filePath: result.folder), home: home)
            var line = "\(result.name)  \(result.harnessID.displayName): \(result.state.title)  (in \(folder))"
            if !result.missingVariables.isEmpty { line += "  missing: \(result.missingVariables.joined(separator: ", "))" }
            if let tools = result.tools, result.state == .connected { line += "  \(tools.count) tool\(tools.count == 1 ? "" : "s")" }
            lines.append(line)
            for detail in (result.detail ?? "").split(separator: "\n") { lines.append("  " + detail) }
        }
        return lines.isEmpty ? "No servers to check." : lines.joined(separator: "\n")
    }

    /// Prints the plan's changes; with `--yes` writes them.
    static func runMCPPlan(_ plan: MCPSwitches.Plan, yes: Bool, env: HarnessEnvironment, out: (String) -> Void) throws -> Int32 {
        guard !plan.changesNothing else {
            out("\(plan.title): nothing to change, it is already so.")
            return 0
        }
        var lines = [plan.title + "."]
        for (file, units) in plan.excludes.sorted(by: { $0.key.path < $1.key.path }) {
            lines.append("Adds to AKit's MCP block in \(FileWalk.tilde(file, home: env.homeDirectory)): \(units.map { "/" + $0 }.joined(separator: ", "))")
        }
        for change in plan.changes {
            lines.append("\(change.creates ? "Creates" : "Changes") \(FileWalk.tilde(change.file, home: env.homeDirectory)):")
            lines += TextDiff.unified(change.diff)
        }
        lines += plan.notes
        guard yes else {
            out((lines + ["Run again with --yes to do it."]).joined(separator: "\n"))
            return 0
        }
        let backups: [URL]
        do { backups = try MCPProjectSwitch.apply(plan, home: env.homeDirectory) } catch { throw Failure(message: error.message) }
        lines.append("Done." + (backups.isEmpty ? "" : " Backups: \(backups.map { FileWalk.tilde($0, home: env.homeDirectory) }.joined(separator: ", "))."))
        out(lines.joined(separator: "\n"))
        return 0
    }

    /// One line per server: name, file, state in each harness; with `details`, the folders.
    static func mcpStatesText(_ servers: [MCPServer], projects: [URL], details: Bool, env: HarnessEnvironment) -> String {
        let home = env.homeDirectory
        let statuses = MCPSwitches.statuses(of: servers, projects: projects, in: env)
        var lines: [String] = []
        let connectors: String = switch MCPSwitches.connectorsOff(in: env) {
        case true?: "Off"
        case false?: "On"
        case nil: "Unknown (Claude Code's settings can't be read)"
        }
        lines.append("claude.ai connectors (Claude Code): \(connectors)")
        for server in servers.sorted(by: { ($0.name, $0.file.path) < ($1.name, $1.file.path) }) {
            let parts = MCPSwitches.harnesses.compactMap { harness -> String? in
                guard let options = MCPSwitches.options(for: server, harness: harness, in: env) else { return nil }
                if options.unavailable != nil { return "\(harness.displayName): no switch" }
                guard let status = statuses[server.id]?[harness] else { return nil }
                if let unknown = status.unknown { return "\(harness.displayName): unknown (\(unknown))" }
                let outside = status.outsideAKit.isEmpty ? "" : " (\(status.outsideAKit.count) made outside AKit)"
                return "\(harness.displayName): \(status.title)\(outside)"
            }
            lines.append("\(server.name)  \(parts.joined(separator: ", "))  \(FileWalk.tilde(server.file, home: home))")
            if details {
                for harness in MCPSwitches.harnesses {
                    for folder in statuses[server.id]?[harness]?.offIn ?? [] {
                        lines.append("  \(harness.displayName) off in \(FileWalk.tilde(URL(filePath: folder), home: home))")
                    }
                    for entry in statuses[server.id]?[harness]?.outsideAKit ?? [] {
                        lines.append("  \(harness.displayName): made outside AKit: \(entry)")
                    }
                    for rule in statuses[server.id]?[harness]?.partlyDenied ?? [] {
                        lines.append("  \(harness.displayName): denied by a rule AKit didn't write: \(rule)")
                    }
                }
            }
        }
        return lines.joined(separator: "\n")
    }

    /// `akit mcp state --json`: each server's switches, Pi's exposure, the variables it needs
    /// (names only, and whether AKit's Keychain has each; never a value) and its last saved check.
    static func mcpStatesJSON(_ servers: [MCPServer], projects: [URL], secrets: any SecretStore, env: HarnessEnvironment) -> String {
        struct Switch: Encodable {
            let noSwitch: String?, unknown: String?, offEverywhere: Bool, offIn: [String], outsideAKit: [String], partlyDenied: [String]
            let exposure: String?
        }
        struct Variable: Encodable { let name: String, inKeychain: Bool }
        struct Check: Encodable { let harness: String, folder: String, state: String, detail: String?, missingVariables: [String], checkedAt: Date }
        struct Server: Encodable {
            let name: String, file: String, transport: String, harnesses: [String: Switch], variables: [Variable], checks: [Check], warnings: [String]
        }
        struct Output: Encodable { let connectorsOff: Bool?, servers: [Server] }
        let home = env.homeDirectory
        let statuses = MCPSwitches.statuses(of: servers, projects: projects, in: env)
        let saved = MCPCheckStore.load(home: home)
        let tilde = { (path: String) in
            URL(filePath: path).standardizedFileURL.path == home.standardizedFileURL.path ? "~" : FileWalk.tilde(URL(filePath: path), home: home)
        }
        let entries = servers.sorted { ($0.name, $0.file.path) < ($1.name, $1.file.path) }.map { server in
            var harnesses: [String: Switch] = [:]
            for harness in MCPSwitches.harnesses {
                guard let options = MCPSwitches.options(for: server, harness: harness, in: env) else { continue }
                let status = statuses[server.id]?[harness]
                harnesses[harness.rawValue] = Switch(noSwitch: options.unavailable, unknown: status?.unknown,
                                                     offEverywhere: status?.offEverywhere ?? false, offIn: (status?.offIn ?? []).map(tilde),
                                                     outsideAKit: status?.outsideAKit ?? [], partlyDenied: status?.partlyDenied ?? [],
                                                     exposure: harness == .pi ? MCPSwitches.piExposure(of: server, in: env) : nil)
            }
            let checks = MCPCheck.requests(for: [server], context: nil, home: home).compactMap { request in
                saved[MCPCheckResult.key(harness: request.harness.rawValue, name: server.name, folder: request.folder.standardizedFileURL.path)]
            }.map {
                Check(harness: $0.harness, folder: tilde($0.folder), state: $0.state.rawValue, detail: $0.detail, missingVariables: $0.missingVariables,
                      checkedAt: $0.checkedAt)
            }
            return Server(name: server.name, file: FileWalk.tilde(server.file, home: home), transport: server.transport.title, harnesses: harnesses,
                          variables: server.variables.map { Variable(name: $0, inKeychain: secrets.contains($0)) }, checks: checks,
                          warnings: server.warnings)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        let output = Output(connectorsOff: MCPSwitches.connectorsOff(in: env), servers: entries)
        return (try? encoder.encode(output)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
    }
}
