import AKitFoundation
import Foundation
import Testing
@testable import AKitLab

/// Papercuts in a temporary fake home.
struct PapercutsTests {
    let home: URL
    let fm = FileManager.default

    init() throws {
        home = fm.temporaryDirectory.appending(path: "akit-papercuts-\(UUID().uuidString)")
        try fm.createDirectory(at: home, withIntermediateDirectories: true)
    }

    var env: HarnessEnvironment { HarnessEnvironment(homeDirectory: home) }
    var project: URL { home.appending(path: "Projects/app") }

    func fields(_ got: String = "exit 2", skill: String? = nil, tool: String? = nil, command: String? = nil) -> Papercuts.Fields {
        Papercuts.Fields(tried: "make test", expected: "the tests run", got: got, fix: "say the scheme", tool: tool, skill: skill, command: command)
    }

    @Test func aRecordTakesItsSessionFromTheAgentsShell() {
        let pi = Papercuts.record(fields(), variables: ["PI_SESSION_ID": "s-1", "PI_SESSION_FILE": "/x.jsonl"], project: project)
        #expect(pi.harness == "pi" && pi.session == "s-1" && pi.project == project.path)
        let claude = Papercuts.record(fields(), variables: ["CLAUDE_CODE_SESSION_ID": "c-1"], project: project)
        #expect(claude.harness == "claude-code" && claude.session == "c-1")
        let terminal = Papercuts.record(fields(), variables: ["PI_SESSION_ID": ""], project: project)
        #expect(terminal.harness == nil && terminal.session == nil)
    }

    @Test func eachFieldIsOneLineWithSecretsMaskedAndCut() {
        let record = Papercuts.record(fields("401 with\n  token ghp_abcdefghijklmnopqrstuvwxyz0123456789\n"), variables: [:], project: project)
        #expect(record.got == "401 with token \(SecretFilter.mask)")
        let long = Papercuts.record(fields(String(repeating: "x", count: 900)), variables: [:], project: project)
        #expect(long.got.count == Papercuts.fieldLimit && long.got.hasSuffix("…"))
    }

    @Test func papercutsAreAppendedAndReadBack() throws {
        let first = Papercuts.record(fields(skill: "akit-context"), variables: [:], project: project, now: Date(timeIntervalSince1970: 1_800_000_000))
        let second = Papercuts.record(fields(tool: "bash", command: "make test"), variables: [:], project: project, now: Date(timeIntervalSince1970: 1_800_000_060))
        try Papercuts.append(first, env: env)
        try Papercuts.append(second, env: env)
        // A torn line (a crash mid-write) is skipped, the rest still reads.
        let handle = try FileHandle(forWritingTo: Papercuts.file(env: env))
        try handle.seekToEnd()
        try handle.write(contentsOf: Data("{\"id\": \"half".utf8))
        try handle.close()
        #expect(Papercuts.records(env: env) == [first, second])
        let mode = try fm.attributesOfItem(atPath: Papercuts.file(env: env).path)[.posixPermissions] as? Int
        #expect(mode == 0o600)
    }

    @Test func groupsCountBySkillThenToolThenCommandLargestFirst() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let records = [
            Papercuts.record(fields(skill: "akit", tool: "bash"), variables: [:], project: project, now: now),
            Papercuts.record(fields(tool: "bash", command: "make test"), variables: [:], project: project, now: now),
            Papercuts.record(fields(tool: "bash"), variables: [:], project: project, now: now),
            Papercuts.record(fields(command: "make test"), variables: [:], project: project, now: now),
            Papercuts.record(fields(), variables: [:], project: project, now: now),
            Papercuts.record(fields(skill: "old"), variables: [:], project: project, now: now.addingTimeInterval(-40 * 86_400)),
        ]
        let groups = Papercuts.groups(records, since: now.addingTimeInterval(-30 * 86_400))
        #expect(groups.map(\.name) == ["tool bash", "command make test", "other", "skill akit"])
        #expect(groups.map(\.records.count) == [2, 1, 1, 1])
    }
}
