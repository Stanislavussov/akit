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
                                        The papercuts of the last N days (default 30) by what
                                        failed, the largest group first. --json: {days, groups:
                                        [{group, count, papercuts: [{id, time, harness, session,
                                        project, tried, expected, got, fix, skill, tool, command}]}]}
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
        let groups: [PapercutGroupAnswer]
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
            guard let days = Int(daysText ?? "30"), days > 0 else { throw Failure(message: "--days needs a whole number of days, like 30.") }
            let since = now.addingTimeInterval(-Double(days) * 86_400)
            let groups = Papercuts.groups(Papercuts.records(env: env), since: since)
            if json {
                out(encode(PapercutListAnswer(days: days, groups: groups.map { PapercutGroupAnswer(group: $0.name, count: $0.records.count, papercuts: $0.records.map(PapercutAnswer.init)) })))
            } else {
                out(papercutLines(groups, days: days).joined(separator: "\n"))
            }
            return 0
        default:
            throw Failure(message: "Use: akit papercut add|list. akit papercut --help lists them.")
        }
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
