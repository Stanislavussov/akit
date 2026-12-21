import AKitFoundation
import AKitLab
import Foundation

/// `akit papercut`: what an agent files when a command, tool, skill or instruction fails or misleads
/// it, so the failure is counted instead of forgotten (docs/design/agent-reports.md, "Papercuts").
/// Local only: `~/.akit/local/papercuts.jsonl`.
extension AKitCLI {
    static let papercutUsage = """
    akit papercut: what an agent files when a command, tool, skill or instruction fails or misleads
    it, then it goes on with the task (docs/design/agent-reports.md, "Papercuts"). Kept on this Mac
    only, in ~/.akit/local/papercuts.jsonl.

      akit papercut add --tried TEXT --expected TEXT --got TEXT --fix TEXT
                        [--skill NAME] [--tool NAME] [--command TEXT] [--json]
                                        Files one papercut: what you tried, what you expected, what
                                        happened, a possible fix (each one line, up to 500
                                        characters; secrets masked). --skill, --tool, --command:
                                        what failed; it is counted under the first given. The
                                        session comes from PI_SESSION_ID or CLAUDE_CODE_SESSION_ID.
                                        --json: {id, file}
      akit papercut list [--days N] [--json]
                                        First "AKit itself": what went wrong in AKit in the last N
                                        days (default 30), per akit command and app screen (calls,
                                        failures, retries, --help after a failure, the slowest
                                        call, the common errors), the commands nobody ran, and the
                                        papercuts about AKit (docs/design/agent-reports.md, "AKit
                                        itself"). Then the papercuts by what failed, the largest
                                        group first. --json: {days, akit: {calls, failed, parts:
                                        [{kind, name, count, failures, retried, helpAfterFailure,
                                        slowestMs, errors: [{text, count}]}], unused,
                                        papercutGroups}, groups: [{group, count, papercuts: [{id,
                                        time, harness, session, project, tried, expected, got,
                                        fix, skill, tool, command}]}]}
      akit papercut backfill [--days N] [--json]
                                        Adds the AKit commands agents ran in the Pi and Claude
                                        Code sessions of the last N days (default 30)
                                        before the call log began, so "AKit itself" has data from
                                        before it. Only reads the sessions. --json: {added, file}
    """

    struct PapercutAddAnswer: Encodable {
        let id: String
        let file: String
    }

    struct PapercutAnswer: Encodable {
        let id: String
        let time: String
        let harness: String?
        let session: String?
        let project: String
        let tried: String
        let expected: String
        let got: String
        let fix: String
        let skill: String?
        let tool: String?
        let command: String?

        init(_ record: Papercuts.Record) {
            id = record.id
            time = record.time.formatted(.iso8601)
            harness = record.harness
            session = record.session
            project = record.project
            tried = record.tried
            expected = record.expected
            got = record.got
            fix = record.fix
            skill = record.skill
            tool = record.tool
            command = record.command
        }
    }

    struct PapercutGroupAnswer: Encodable {
        let group: String
        let count: Int
        let papercuts: [PapercutAnswer]
    }

    struct PapercutListAnswer: Encodable {
        let days: Int
        let akit: AKitItselfAnswer
        let groups: [PapercutGroupAnswer]
    }

    struct AKitItselfAnswer: Encodable {
        struct Part: Encodable {
            struct Error: Encodable {
                let text: String
                let count: Int
            }

            let kind: String
            let name: String
            let count: Int
            let failures: Int
            let retried: Int
            let helpAfterFailure: Int
            let slowestMs: Int?
            let errors: [Error]

            init(_ part: UsageLog.Part) {
                kind = part.kind.rawValue
                name = part.name
                count = part.count
                failures = part.failures
                retried = part.retried
                helpAfterFailure = part.helpAfterFailure
                slowestMs = part.slowestMs
                errors = part.errors.map { Error(text: $0.text, count: $0.count) }
            }
        }

        let calls: Int
        let failed: Int
        let parts: [Part]
        /// The commands of the usage texts nobody ran in these days.
        let unused: [String]
        /// The papercut groups about AKit: a command starting with `akit`, the skills `akit` and
        /// `akit-context`, the tool AKit.
        let papercutGroups: [String]
    }

    struct PapercutBackfillAnswer: Encodable {
        let added: Int
        let file: String
    }

    static func papercut(_ arguments: [String], env: HarnessEnvironment, cwd: URL, out: (String) -> Void, now: Date = .now) throws -> Int32 {
        var args = Arguments(arguments)
        if args.flag("--help") || args.flag("-h") {
            out(papercutUsage)
            return 0
        }
        let json = args.flag("--json")
        let tried = args.value("--tried"), expected = args.value("--expected"), got = args.value("--got"), fix = args.value("--fix")
        let skill = args.value("--skill"), tool = args.value("--tool"), command = args.value("--command")
        let daysText = args.value("--days")
        let subcommand = args.positional()
        try args.finish()
        switch subcommand {
        case "add":
            try refuse([(daysText != nil, "--days")], command: "papercut add")
            let missing = [("--tried", tried), ("--expected", expected), ("--got", got), ("--fix", fix)]
                .filter { ($0.1 ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.map(\.0)
            guard missing.isEmpty else { throw Failure(message: "akit papercut add needs \(missing.joined(separator: ", ")).") }
            let fields = Papercuts.Fields(tried: tried ?? "", expected: expected ?? "", got: got ?? "", fix: fix ?? "",
                                          tool: tool, skill: skill, command: command)
            let record = Papercuts.record(fields, variables: env.variables, project: cwd, now: now)
            try Papercuts.append(record, env: env)
            let file = Papercuts.file(env: env)
            out(json ? encode(PapercutAddAnswer(id: record.id, file: file.path)) : "Papercut \(record.id) filed under \(record.group).")
            return 0
        case "list":
            try refuse([(tried != nil || expected != nil || got != nil || fix != nil, "--tried, --expected, --got and --fix"),
                        (skill != nil || tool != nil || command != nil, "--skill, --tool and --command")], command: "papercut list")
            let days = try papercutDays(daysText)
            let since = now.addingTimeInterval(-Double(days) * 86_400)
            let groups = Papercuts.groups(Papercuts.records(env: env), since: since)
            let itself = akitItself(UsageLog.parts(UsageLog.records(env: env), since: since), groups: groups)
            if json {
                out(encode(PapercutListAnswer(days: days, akit: itself,
                                              groups: groups.map { PapercutGroupAnswer(group: $0.name, count: $0.records.count, papercuts: $0.records.map(PapercutAnswer.init)) })))
            } else {
                out((akitItselfLines(itself, days: days) + papercutLines(groups, days: days)).joined(separator: "\n"))
            }
            return 0
        case "backfill":
            try refuse([(tried != nil || expected != nil || got != nil || fix != nil, "--tried, --expected, --got and --fix"),
                        (skill != nil || tool != nil || command != nil, "--skill, --tool and --command")], command: "papercut backfill")
            let days = try papercutDays(daysText)
            let records = backfill(UsageLog.records(env: env), calls: UsageLog.sessionCalls(env: env, since: now.addingTimeInterval(-Double(days) * 86_400)),
                                   now: now)
            try UsageLog.append(records, env: env)
            let file = UsageLog.file(env: env)
            out(json ? encode(PapercutBackfillAnswer(added: records.count, file: file.path))
                : "Added \(records.count) akit call\(records.count == 1 ? "" : "s") from past sessions to \(file.path).")
            return 0
        default:
            throw Failure(message: "Use: akit papercut add|list|backfill. akit papercut --help lists them.")
        }
    }

    static func papercutDays(_ text: String?) throws -> Int {
        guard let days = Int(text ?? "30"), days > 0 else { throw Failure(message: "--days needs a whole number of days, like 30.") }
        return days
    }

    /// The session calls older than the call log's first own line and newer than the last one
    /// a backfill added, so running it again adds nothing twice; whole seconds, as the log keeps
    /// them. A failed call gets exit code 1: a session doesn't keep `akit`'s own code apart from
    /// the shell's.
    static func backfill(_ records: [UsageLog.Record], calls: [UsageLog.SessionCall], now: Date) -> [UsageLog.Record] {
        let firstOwn = records.first { $0.fromSession != true }?.time ?? now
        let lastAdded = records.filter { $0.fromSession == true }.map(\.time).max() ?? .distantPast
        return calls.filter { $0.time < firstOwn && $0.time.timeIntervalSince1970.rounded(.down) > lastAdded.timeIntervalSince1970 }.map { call in
            let (command, flags) = callName(call.arguments)
            return UsageLog.Record(time: call.time, kind: .cli, part: command, flags: flags, harness: call.harness, session: call.session,
                                   project: call.project, exit: call.failed ? 1 : 0, ms: call.ms, error: call.error, fromSession: true)
        }
    }

    static func akitItself(_ parts: [UsageLog.Part], groups: [Papercuts.Group]) -> AKitItselfAnswer {
        let calls = parts.filter { $0.kind == .cli }
        let used = Set(calls.map(\.name))
        let unused = knownCommands.subtracting(used).subtracting(serviceCommands).sorted()
        let aboutAKit = groups.map(\.name).filter { name in
            let lowered = name.lowercased()
            return lowered.hasPrefix("command akit") || lowered == "skill akit" || lowered == "skill akit-context" || lowered == "tool akit"
        }
        return AKitItselfAnswer(calls: calls.map(\.count).reduce(0, +), failed: calls.map(\.failures).reduce(0, +),
                                parts: parts.map(AKitItselfAnswer.Part.init), unused: unused, papercutGroups: aboutAKit)
    }

    static func akitItselfLines(_ itself: AKitItselfAnswer, days: Int) -> [String] {
        guard !itself.parts.isEmpty else { return ["AKit itself: no akit calls or app screens logged in the last \(days) days.", ""] }
        let appErrors = itself.parts.filter { $0.kind == UsageLog.Kind.app.rawValue }.map(\.count).reduce(0, +)
        var lines = ["AKit itself, last \(days) days: \(itself.calls) akit calls, \(itself.failed) failed; \(appErrors) app errors"]
        for part in itself.parts where part.failures > 0 {
            lines.append("  " + failureLine(part))
            lines += part.errors.prefix(3).map { "    \($0.count)× \(JSONLines.titleLine($0.text, limit: 160))" }
        }
        let calls = itself.parts.filter { $0.kind == UsageLog.Kind.cli.rawValue }.sorted { ($0.count, $1.name) > ($1.count, $0.name) }
        if !calls.isEmpty { lines.append("  Used: " + calls.prefix(10).map { "\($0.name) \($0.count)" }.joined(separator: ", ")) }
        let screens = itself.parts.filter { $0.kind == UsageLog.Kind.screen.rawValue }.sorted { ($0.count, $1.name) > ($1.count, $0.name) }
        if !screens.isEmpty { lines.append("  Screens opened: " + screens.map { "\($0.name) \($0.count)" }.joined(separator: ", ")) }
        if !itself.unused.isEmpty { lines.append("  " + unusedLine(itself)) }
        if !itself.papercutGroups.isEmpty { lines.append("  Papercuts about AKit: " + itself.papercutGroups.joined(separator: ", ")) }
        return lines + [""]
    }

    /// The commands nobody ran, by their first word: a word none of whose commands ran is named,
    /// the rest only counted (`--json` lists every one).
    static func unusedLine(_ itself: AKitItselfAnswer) -> String {
        let used = Set(itself.parts.filter { $0.kind == UsageLog.Kind.cli.rawValue }.compactMap { $0.name.split(separator: " ").first.map(String.init) })
        let words = Set(itself.unused.compactMap { $0.split(separator: " ").first.map(String.init) })
        let idle = words.subtracting(used).sorted()
        let partly = itself.unused.filter { !idle.contains(String($0.split(separator: " ")[0])) }.count
        var parts: [String] = []
        if !idle.isEmpty { parts.append("no command of " + idle.joined(separator: ", ")) }
        if partly > 0 { parts.append("\(partly) more command\(partly == 1 ? "" : "s") of the others") }
        return "Not run: " + parts.joined(separator: "; ")
    }

    static func failureLine(_ part: AKitItselfAnswer.Part) -> String {
        guard part.kind == UsageLog.Kind.cli.rawValue else { return "app \(part.name): \(part.failures) error\(part.failures == 1 ? "" : "s")" }
        var facts = ["\(part.count) call\(part.count == 1 ? "" : "s")", "\(part.failures) failed"]
        if part.retried > 0 { facts.append("\(part.retried) retried") }
        if part.helpAfterFailure > 0 { facts.append("\(part.helpAfterFailure) --help after a failure") }
        if let slowest = part.slowestMs { facts.append("slowest " + (slowest < 1000 ? "\(slowest) ms" : "\(String(format: "%.1f", Double(slowest) / 1000)) s")) }
        return "akit \(part.name): " + facts.joined(separator: ", ")
    }

    static func papercutLines(_ groups: [Papercuts.Group], days: Int) -> [String] {
        let count = groups.map(\.records.count).reduce(0, +)
        guard count > 0 else { return ["No papercuts in the last \(days) days."] }
        var lines = ["Papercuts, last \(days) days: \(count) in \(groups.count) group\(groups.count == 1 ? "" : "s")"]
        for group in groups {
            lines.append("  \(group.name): \(group.records.count)")
            for record in group.records {
                lines.append("    \(record.id)  \(URL(filePath: record.project).lastPathComponent)  got: \(record.got)  fix: \(record.fix)")
            }
        }
        return lines
    }
}
