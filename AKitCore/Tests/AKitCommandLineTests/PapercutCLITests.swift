import Foundation
import Testing
import AKitFoundation
@testable import AKitLab
@testable import AKitCommandLine

/// `akit papercut` in a temporary fake home, run from a Pi shell.
struct PapercutCLITests {
    let home: URL
    let fm = FileManager.default

    init() throws {
        home = fm.temporaryDirectory.appending(path: "akit-cli-papercut-\(UUID().uuidString)")
        try fm.createDirectory(at: home, withIntermediateDirectories: true)
    }

    var env: HarnessEnvironment { HarnessEnvironment(homeDirectory: home, variables: ["HOME": home.path, "PI_SESSION_ID": "s-1"]) }

    func akit(_ arguments: String...) async -> (code: Int32, out: String, err: String) {
        var out: [String] = [], err: [String] = []
        let code = await AKitCLI.run(arguments, env: env, cwd: home.appending(path: "Projects/app"), projectsRoot: home.appending(path: "Projects"),
                                     hostName: "TestMac.local", out: { out.append($0) }, err: { err.append($0) })
        return (code, out.joined(separator: "\n"), err.joined(separator: "\n"))
    }

    @Test func anAgentFilesAPapercutAndListsItByWhatFailed() async throws {
        defer { try? fm.removeItem(at: home) }
        let added = await akit("papercut", "add", "--tried", "akit kb propose --attach shot.png", "--expected", "the image in the note",
                               "--got", "unknown flag --attach", "--fix", "update akit", "--skill", "akit-context")
        #expect(added.code == 0, "\(added.err)")
        #expect(added.out.hasPrefix("Papercut ") && added.out.hasSuffix(" filed under skill akit-context."))
        let record = try #require(Papercuts.records(env: env).first)
        #expect(record.harness == "pi" && record.session == "s-1" && record.project == home.appending(path: "Projects/app").path)
        #expect(await akit("papercut", "list").out.hasSuffix("""

            Papercuts, last 30 days: 1 in 1 group
              skill akit-context: 1
                \(record.id)  app  got: unknown flag --attach  fix: update akit
            """))
        let json = await akit("papercut", "list", "--days", "7", "--json")
        #expect(json.out.contains(#""group" : "skill akit-context""#) && json.out.contains(#""session" : "s-1""#) && json.out.contains(#""days" : 7"#))
    }

    @Test func aPapercutNeedsAllFourFields() async {
        defer { try? fm.removeItem(at: home) }
        let missing = await akit("papercut", "add", "--tried", "x", "--got", " ")
        #expect(missing.code != 0)
        #expect(missing.err.contains("akit papercut add needs --expected, --got, --fix."))
        #expect(!fm.fileExists(atPath: Papercuts.file(env: env).path))
        #expect(await akit("papercut", "list").out.hasSuffix("\nNo papercuts in the last 30 days."))
        #expect(await akit("papercut", "list", "--skill", "x").err.contains("--skill, --tool and --command doesn't go with akit papercut list."))
    }

    @Test func eachCallIsLoggedWithItsCommandAndFlagNamesButNoValues() async throws {
        defer { try? fm.removeItem(at: home) }
        _ = await akit("papercut", "list", "--days", "7")
        let failed = await akit("papercut", "list", "--days", "secret-value")
        #expect(failed.code == 2)
        _ = await akit("record-session", "--harness", "pi")
        let records = UsageLog.records(env: env)
        #expect(records.map(\.part) == ["papercut list", "papercut list"])
        #expect(records[0].flags == ["--days"] && records[0].exit == 0 && records[0].error == nil && records[0].session == "s-1")
        #expect(records[1].exit == 2 && records[1].error == "akit: --days needs a whole number of days, like 30.")
        let line = try String(contentsOf: UsageLog.file(env: env), encoding: .utf8)
        #expect(!line.contains("secret-value"))
        #expect(AKitCLI.callName(["kb", "show", "area/note", "--json"]) == ("kb show", ["--json"]))
        #expect(AKitCLI.callName(["remove", "my-skill"]) == ("remove", []))
        #expect(AKitCLI.callName(["--help"]) == ("", ["--help"]))
    }

    @Test func listShowsWhatWentWrongInAKitAndBackfillAddsOlderSessionCallsOnce() async throws {
        defer { try? fm.removeItem(at: home) }
        let now = Date()
        let call = { (seconds: TimeInterval, failed: Bool) in
            UsageLog.SessionCall(time: now.addingTimeInterval(seconds), harness: "pi", session: "p-1", project: "/x", arguments: ["kb", "show", "a"],
                                 failed: failed, error: failed ? "akit: No note “a”." : nil, ms: 50)
        }
        let first = AKitCLI.backfill([], calls: [call(-120, true), call(-60, false), call(10, false)], now: now)
        #expect(first.map(\.exit) == [1, 0] && first.allSatisfy { $0.fromSession == true && $0.part == "kb show" })
        try UsageLog.append(first, env: env)
        #expect(AKitCLI.backfill(UsageLog.records(env: env), calls: [call(-120, true), call(-60, false)], now: now).isEmpty)
        try Papercuts.append(Papercuts.record(.init(tried: "akit kb show", expected: "a note", got: "none", fix: "x", command: "akit kb show"),
                                              variables: [:], project: home), env: env)
        let text = await akit("papercut", "list").out
        #expect(text.hasPrefix("""
            AKit itself, last 30 days: 2 akit calls, 1 failed; 0 app errors
              akit kb show: 2 calls, 1 failed, 1 retried, slowest 50 ms
                1× akit: No note “a”.
              Used: kb show 2
            """))
        #expect(text.contains("  Papercuts about AKit: command akit kb show\n"))
        let json = await akit("papercut", "list", "--json").out
        #expect(json.contains(#""papercutGroups" : ["#) && json.contains(#""retried" : 1"#) && json.contains(#""unused" : ["#))
    }
}
