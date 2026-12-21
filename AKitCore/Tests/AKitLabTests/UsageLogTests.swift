import AKitFoundation
import Foundation
import Testing
@testable import AKitLab

/// The call log in a temporary fake home.
struct UsageLogTests {
    let home: URL
    let fm = FileManager.default
    let start = Date(timeIntervalSince1970: 1_800_000_000)

    init() throws {
        home = fm.temporaryDirectory.appending(path: "akit-usage-\(UUID().uuidString)")
        try fm.createDirectory(at: home, withIntermediateDirectories: true)
    }

    var env: HarnessEnvironment { HarnessEnvironment(homeDirectory: home) }

    func call(_ command: String, at seconds: TimeInterval, exit: Int32 = 0, flags: [String] = [], session: String = "s-1",
              error: String? = nil, ms: Int = 10) -> UsageLog.Record {
        UsageLog.call(command, flags: flags, variables: ["PI_SESSION_ID": session], project: home, exit: exit, ms: ms, error: error,
                      now: start.addingTimeInterval(seconds))
    }

    @Test func aCallKeepsItsErrorOnlyWhenItFailedMaskedOnOneLine() throws {
        let ok = call("kb show", at: 0, error: "akit: warning")
        #expect(ok.error == nil && !ok.failed && ok.harness == "pi" && ok.session == "s-1")
        let failed = call("kb show", at: 1, exit: 2, error: "akit: 401 with\n token ghp_abcdefghijklmnopqrstuvwxyz0123456789")
        #expect(failed.failed && failed.error == "akit: 401 with token \(SecretFilter.mask)")
        try UsageLog.append([ok, failed], env: env)
        #expect(UsageLog.records(env: env) == [ok, failed])
        let mode = try fm.attributesOfItem(atPath: UsageLog.file(env: env).path)[.posixPermissions] as? Int
        #expect(mode == 0o600)
    }

    @Test func partsCountFailuresRetriesAndHelpAfterAFailure() {
        let records = [
            call("kb show", at: 0, exit: 2, error: "akit: No note “a”."),
            call("kb show", at: 30, exit: 2, error: "akit: No note “a”.", ms: 900),
            call("kb show", at: 60),
            call("kb propose", at: 100, exit: 2, error: "akit: needs --title."),
            call("kb", at: 120, flags: ["--help"]),
            // Another session, and a retry too late to count.
            call("kb show", at: 0, exit: 2, session: "s-2"),
            call("kb show", at: 400, session: "s-2"),
            UsageLog.Record(time: start, kind: .app, part: "InstructionsView", action: "remove()", error: "Couldn't remove it"),
            UsageLog.Record(time: start, kind: .screen, part: "sessions"),
        ]
        let parts = UsageLog.parts(records, since: start.addingTimeInterval(-1))
        #expect(parts.map(\.name) == ["kb show", "InstructionsView", "kb propose", "kb", "sessions"])
        let show = parts[0]
        #expect(show.count == 5 && show.failures == 3 && show.retried == 2 && show.helpAfterFailure == 0 && show.slowestMs == 900)
        #expect(show.errors.map(\.text) == ["akit: No note “a”."] && show.errors.map(\.count) == [2])
        #expect(parts[1].failures == 1 && parts[1].kind == .app)
        #expect(parts[2].helpAfterFailure == 1 && parts[2].retried == 0)
        #expect(parts[4].count == 1 && parts[4].failures == 0)
        #expect(UsageLog.parts(records, since: start.addingTimeInterval(1)).map(\.name) == ["kb show", "kb propose", "kb"])
    }

    @Test func aFailedShellLineCountsAgainstAKitOnlyWithItsErrorLineOrAlone() {
        func calls(_ command: String, _ output: String, failed: Bool = true) -> [UsageLog.SessionCall] {
            UsageLog.akitCalls(in: command, output: output, failed: failed, time: start, harness: "pi", session: nil, project: nil, ms: 5)
        }
        let alone = calls("akit kb show x --json", "Exit code 2")
        #expect(alone.map(\.arguments) == [["kb", "show", "x", "--json"]] && alone[0].failed && alone[0].error == nil && alone[0].ms == 5)
        let piped = calls("akit kb notes --json | jq '.[0'", "jq: error: syntax error")
        #expect(piped.count == 1 && !piped[0].failed)
        let both = calls("cd app && akit kb notes area && akit kb show a/b", "akit: No note “a/b”.\nExit code 2")
        #expect(both.map(\.arguments) == [["kb", "notes", "area"], ["kb", "show", "a/b"]])
        #expect(!both[0].failed && both[1].failed && both[1].error == "akit: No note “a/b”." && both[1].ms == nil)
        #expect(calls("echo akitten; ls ~/.akit", "", failed: false).isEmpty)
        #expect(calls("x=$(akit kb path a)", "", failed: false).map(\.arguments) == [["kb", "path", "a"]])
    }

    @Test func sessionCallsComeFromClaudeCodeAndPiLogs() throws {
        let claude = home.appending(path: ".claude/projects/-Users-me-app/c-1.jsonl")
        try fm.createDirectory(at: claude.deletingLastPathComponent(), withIntermediateDirectories: true)
        try """
        {"type":"assistant","timestamp":"2027-01-15T08:00:00.000Z","sessionId":"c-1","cwd":"/Users/me/app","message":{"content":[{"type":"tool_use","id":"t1","name":"Bash","input":{"command":"akit kb show a"}}]}}
        {"type":"user","timestamp":"2027-01-15T08:00:01.000Z","message":{"content":[{"type":"tool_result","tool_use_id":"t1","is_error":true,"content":"Exit code 2\\nakit: No note “a”."}]}}
        {"type":"assistant","timestamp":"2027-01-15T08:01:00.000Z","message":{"content":[{"type":"tool_use","id":"t2","name":"Bash","input":{"command":"ls"}}]}}
        """.write(to: claude, atomically: true, encoding: .utf8)
        let pi = home.appending(path: ".pi/agent/sessions/--Users-me-app--/p-1.jsonl")
        try fm.createDirectory(at: pi.deletingLastPathComponent(), withIntermediateDirectories: true)
        try """
        {"type":"session","id":"p-1","cwd":"/Users/me/app","timestamp":"2027-01-15T09:00:00.000Z"}
        {"type":"message","timestamp":"2027-01-15T09:00:01.000Z","message":{"role":"assistant","content":[{"type":"toolCall","id":"b1","name":"bash","arguments":{"command":"akit notebook show --json"}}]}}
        {"type":"message","timestamp":"2027-01-15T09:00:02.000Z","message":{"role":"toolResult","toolCallId":"b1","toolName":"bash","isError":false,"durationMs":120,"content":[{"type":"text","text":"{}"}]}}
        """.write(to: pi, atomically: true, encoding: .utf8)
        let calls = UsageLog.sessionCalls(env: env, since: .distantPast)
        #expect(calls.map(\.arguments) == [["kb", "show", "a"], ["notebook", "show", "--json"]])
        #expect(calls[0].harness == "claude-code" && calls[0].session == "c-1" && calls[0].project == "/Users/me/app" && calls[0].failed)
        #expect(calls[0].error == "akit: No note “a”.")
        #expect(calls[1].harness == "pi" && calls[1].session == "p-1" && !calls[1].failed && calls[1].ms == 120)
    }
}
