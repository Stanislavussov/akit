import Foundation
import Testing
import AKitFoundation
import AKitLab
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
        #expect(await akit("papercut", "list").out == """
            Papercuts, last 30 days: 1 in 1 group
              skill akit-context: 1
                \(record.id)  app  got: unknown flag --attach  fix: update akit
            """)
        let json = await akit("papercut", "list", "--days", "7", "--json")
        #expect(json.out.contains(#""group" : "skill akit-context""#) && json.out.contains(#""session" : "s-1""#) && json.out.contains(#""days" : 7"#))
    }

    @Test func aPapercutNeedsAllFourFields() async {
        defer { try? fm.removeItem(at: home) }
        let missing = await akit("papercut", "add", "--tried", "x", "--got", " ")
        #expect(missing.code != 0)
        #expect(missing.err.contains("akit papercut add needs --expected, --got, --fix."))
        #expect(!fm.fileExists(atPath: Papercuts.file(env: env).path))
        #expect(await akit("papercut", "list").out == "No papercuts in the last 30 days.")
        #expect(await akit("papercut", "list", "--skill", "x").err.contains("--skill, --tool and --command doesn't go with akit papercut list."))
    }
}
