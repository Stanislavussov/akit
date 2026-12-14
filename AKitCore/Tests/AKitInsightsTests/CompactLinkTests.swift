import Foundation
import Testing
import AKitBrain
@testable import AKitCommandLine
@testable import AKitInsights
@testable import AKitFoundation

/// After a compaction: `akit compact-save` / `compact-note`, the Claude plugin's hook scripts. A
/// temporary fake home with a fake checkout; real logs and folders are never touched.
struct CompactLinkTests {
    let home: URL
    let fm = FileManager.default

    init() throws {
        home = fm.temporaryDirectory.appending(path: "akit-compact-\(UUID().uuidString)")
        try fm.createDirectory(at: home, withIntermediateDirectories: true)
    }

    var env: HarnessEnvironment { HarnessEnvironment(homeDirectory: home, variables: ["HOME": home.path]) }

    /// 2026-09-20 10:00 UTC.
    let now = Date(timeIntervalSince1970: 1_789_862_400 + 36_000)

    @discardableResult
    func write(_ path: String, _ text: String) throws -> URL {
        let url = home.appending(path: path)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
        return url
    }

    func json(_ object: [String: String]) throws -> Data {
        try JSONSerialization.data(withJSONObject: object)
    }

    func read(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    /// A Claude Code log with one compaction behind it; a message quoting the boundary field has
    /// its quotes escaped, as in a real log, and doesn't count.
    func claudeLog() throws -> URL {
        try write("logs/s1.jsonl", [
            #"{"type":"user","message":{"content":"start"}}"#,
            #"{"type":"system","subtype":"compact_boundary","compactMetadata":{"trigger":"auto"}}"#,
            #"{"type":"user","isCompactSummary":true,"message":{"content":"first summary"}}"#,
            #"{"type":"assistant","message":{"content":"the line has \"subtype\":\"compact_boundary\" in it"}}"#,
        ].joined(separator: "\n") + "\n")
    }

    @Test func claudeSaveKeepsTheSummaryWithTheLogPositionAndKeepsItOutOfCommits() throws {
        let log = try claudeLog()
        try fm.createDirectory(at: home.appending(path: "repo/src/deep"), withIntermediateDirectories: true)
        let exclude = try write("repo/.git/info/exclude", "# git ls-files --others\n*.log")
        let input = try json(["session_id": "s1", "cwd": home.appending(path: "repo/src/deep").path, "transcript_path": log.path,
                              "trigger": "auto", "compact_summary": "Summary A: changed Foo.swift"])

        let note = try CompactLink.run(save: true, arguments: ["--harness", "claude"], stdin: input, env: env, now: now)

        let file = home.appending(path: "repo/.pi/plans/s1-compact/COMPACT.md")
        let text = try read(file)
        #expect(text.hasPrefix("---\nkind: compact\ntitle: Latest compaction summary of session s1\nsessions: [s1]\nstatus: active\nupdated: 2026-09-20\n---\n"))
        #expect(text.contains("- Harness: Claude Code (trigger: auto), saved 2026-09-20"))
        #expect(text.contains("- Session log: `\(log.path)`"))
        #expect(text.contains("- Summarized: lines 1–4 of the log, everything before its compaction 2"))
        #expect(text.hasSuffix("## Summary\n\nSummary A: changed Foo.swift\n"))
        #expect(try fm.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int == 0o600)
        #expect(note.contains("- Session log: \(log.path)") && note.contains("- Latest summary saved in: \(file.path)"))
        #expect(note.contains("lines 1–4 of the log"))
        #expect(try read(exclude) == "# git ls-files --others\n*.log\n/.pi/plans/\n")

        // The next compaction replaces the summary; the exclude line is not repeated.
        let again = try json(["session_id": "s1", "cwd": home.appending(path: "repo").path, "transcript_path": log.path,
                              "compact_summary": "Summary B"])
        _ = try CompactLink.run(save: true, arguments: ["--harness", "claude"], stdin: again, env: env, now: now)
        let replaced = try read(file)
        #expect(replaced.contains("Summary B") && !replaced.contains("Summary A"))
        #expect(try read(exclude) == "# git ls-files --others\n*.log\n/.pi/plans/\n")
    }

    @Test func aWorktreeKeepsItsOwnFolderAndTheSharedExclude() throws {
        try write("main/.git/HEAD", "ref: refs/heads/master\n")
        try write("main/.git/worktrees/feature/commondir", "../..\n")
        try write("wt/.git", "gitdir: \(home.appending(path: "main/.git/worktrees/feature").path)\n")
        let input = try json(["session_id": "w1", "cwd": home.appending(path: "wt").path, "compact_summary": "Summary"])

        _ = try CompactLink.run(save: true, arguments: ["--harness", "claude"], stdin: input, env: env, now: now)

        #expect(fm.fileExists(atPath: home.appending(path: "wt/.pi/plans/w1-compact/COMPACT.md").path))
        #expect(try read(home.appending(path: "main/.git/info/exclude")) == "/.pi/plans/\n")
    }

    @Test func outsideGitTheFolderIsInTheHomeFolder() throws {
        let input = try json(["session_id": "s2", "cwd": "/", "compact_summary": "Summary"])

        let note = try CompactLink.run(save: true, arguments: ["--harness", "claude"], stdin: input, env: env, now: now)

        let file = home.appending(path: ".pi/plans/s2-compact/COMPACT.md")
        #expect(try read(file).contains("Summary") && note.contains(file.path))
        // Without a log path there is no log to point to.
        #expect(!note.contains("Session log"))
    }

    @Test func piSaveNamesTheKeptEntryAndTheCompactionByLine() throws {
        // A nested `"id":"k1"` is not entry k1; the entry itself is on line 3.
        let log = try write("pi/2026-09-20T10-00-00-000Z_p1.jsonl", [
            #"{"type":"session","id":"p1","cwd":"/work"}"#,
            #"{"type":"custom","id":"x9","parentId":"p1","data":{"id":"k1"}}"#,
            #"{"type":"message","id":"k1","parentId":"x9","message":{"role":"user","content":"keep me"}}"#,
            #"{"type":"compaction","id":"c1","parentId":"k1","summary":"Pi summary","firstKeptEntryId":"k1"}"#,
        ].joined(separator: "\n"))
        let input = try json(["session_id": "p1", "cwd": "/", "transcript_path": log.path, "trigger": "threshold",
                              "compact_summary": "Pi summary", "compaction_id": "c1", "first_kept_entry_id": "k1"])

        let note = try CompactLink.run(save: true, arguments: ["--harness", "pi"], stdin: input, env: env, now: now)

        let text = try read(home.appending(path: ".pi/plans/p1-compact/COMPACT.md"))
        #expect(text.contains("- Harness: Pi (trigger: threshold)"))
        #expect(text.contains("- Summarized: the entries before line 3 (entry `k1`); the compaction is line 4"))
        #expect(note.contains("the entries before line 3 (entry `k1`); the compaction is line 4"))
    }

    @Test func aContinuedPiSessionLinksBackThroughEveryEarlierSession() throws {
        let first = try write("pi/a_first.jsonl", #"{"type":"session","id":"first","cwd":"/"}"# + "\n")
        let second = try write("pi/b_second.jsonl", #"{"type":"session","id":"second","cwd":"/","parentSession":"\#(first.path)"}"# + "\n")
        let third = try write("pi/c_third.jsonl", [
            #"{"type":"session","id":"third","cwd":"/","parentSession":"\#(second.path)"}"#,
            #"{"type":"compaction","id":"c1","summary":"Third summary","firstKeptEntryId":"c1"}"#,
        ].joined(separator: "\n"))
        let input = try json(["session_id": "third", "cwd": "/", "transcript_path": third.path,
                              "compact_summary": "Third summary", "compaction_id": "c1", "first_kept_entry_id": "c1"])

        let note = try CompactLink.run(save: true, arguments: ["--harness", "pi"], stdin: input, env: env, now: now)

        #expect(note.contains("- Continues the sessions (newest first): \(second.path) ← \(first.path)"))
        let text = try read(home.appending(path: ".pi/plans/third-compact/COMPACT.md"))
        #expect(text.contains("- Continues the sessions (newest first): `\(second.path)` ← `\(first.path)`"))
        // Two logs naming each other end the chain instead of looping.
        let loopA = home.appending(path: "pi/d_loop.jsonl"), loopB = home.appending(path: "pi/e_loop.jsonl")
        try write("pi/d_loop.jsonl", #"{"type":"session","id":"d","parentSession":"\#(loopB.path)"}"#)
        try write("pi/e_loop.jsonl", #"{"type":"session","id":"e","parentSession":"\#(loopA.path)"}"#)
        #expect(CompactLink.parentLogs(of: loopA.path) == [loopB.path])
    }

    @Test func theNoteAloneWritesNothing() throws {
        let log = try claudeLog()
        let input = try json(["session_id": "s3", "cwd": "/", "transcript_path": log.path, "source": "compact"])

        let note = try CompactLink.run(save: false, arguments: ["--harness", "claude"], stdin: input, env: env, now: now)

        #expect(note == """
            AKit: this session was compacted, and the summary can leave out details. The full session is kept:
            - Session log: \(log.path)
            - Summarized: everything before the log's last line containing "compact_boundary"
            - Latest summary saved in: \(home.appending(path: ".pi/plans/s3-compact/COMPACT.md").path)
            Read the log only for a detail the summary lacks.
            """)
        #expect(!fm.fileExists(atPath: home.appending(path: ".pi").path))
    }

    @Test func refusesBadInputAndSaysWhatItCouldNotWrite() throws {
        func failure(_ arguments: [String], _ input: [String: String], save: Bool = true) -> String? {
            do {
                _ = try CompactLink.run(save: save, arguments: arguments, stdin: try json(input), env: env, now: now)
                return nil
            } catch {
                return (error as? CompactLink.Failure)?.message
            }
        }
        #expect(failure(["--harness", "codex"], ["session_id": "s1"])?.contains("--harness claude") == true)
        #expect(failure(["--harness", "claude"], ["session_id": "../s1", "compact_summary": "x"]) == "no usable session_id on stdin")
        #expect(failure(["--harness", "claude"], ["session_id": "s1", "cwd": "/"]) == "the harness gave no summary to save")
        // `.pi` is a file in the checkout: the folder can't be made.
        try write("repo/.git/HEAD", "ref: refs/heads/master\n")
        try write("repo/.pi", "not a folder")
        let message = failure(["--harness", "claude"], ["session_id": "s1", "cwd": home.appending(path: "repo").path, "compact_summary": "x"])
        #expect(message?.hasPrefix("couldn't write \(home.appending(path: "repo/.pi/plans/s1-compact/COMPACT.md").path)") == true)
    }

    @Test func theCommandLineReportsBackAsTheHooksExpect() async throws {
        var out: [String] = []
        var err: [String] = []
        let input = try json(["session_id": "s4", "cwd": "/", "compact_summary": "Summary"])
        let saved = await AKitCLI.run(["compact-save", "--harness", "pi"], env: env, cwd: home,
                                      out: { out.append($0) }, err: { err.append($0) }, input: { input })
        #expect(saved == 0 && err.isEmpty && out.first?.hasPrefix("AKit: this session was compacted") == true)
        let refused = await AKitCLI.run(["compact-save", "--harness", "pi"], env: env, cwd: home,
                                        out: { out.append($0) }, err: { err.append($0) }, input: { Data() })
        #expect(refused == 1 && err == ["akit compact-save: no hook input on stdin"])
    }

    // MARK: The Claude plugin's hooks

    @Test func theHooksAreWiredToTheirEvents() throws {
        let file = try #require(CapturePlugin.files.first { $0.path == "plugins/akit/hooks/hooks.json" })
        let root = try #require(JSONSerialization.jsonObject(with: Data(file.text.utf8)) as? [String: Any])
        let hooks = try #require(root["hooks"] as? [String: [[String: Any]]])
        func commands(_ event: String, matcher: String? = nil) -> [String] {
            (hooks[event] ?? []).filter { $0["matcher"] as? String == matcher }
                .flatMap { ($0["hooks"] as? [[String: Any]] ?? []).compactMap { $0["command"] as? String } }
        }
        #expect(commands("SessionStart") == [#""${CLAUDE_PLUGIN_ROOT}/hooks/record-session.sh""#])
        #expect(commands("SessionStart", matcher: "compact") == [#""${CLAUDE_PLUGIN_ROOT}/hooks/compact-note.sh""#])
        #expect(commands("PreCompact") == [#""${CLAUDE_PLUGIN_ROOT}/hooks/compact-instructions.sh""#])
        #expect(commands("PostCompact") == [#""${CLAUDE_PLUGIN_ROOT}/hooks/compact-save.sh""#])
        for name in ["compact-note.sh", "compact-instructions.sh", "compact-save.sh"] {
            #expect(CapturePlugin.files.contains { $0.path == "plugins/akit/hooks/\(name)" && $0.executable })
        }
    }

    /// K46: Claude Code's /akit:decide and Pi's /decide and ⌥K send the agent the same prompt.
    @Test func theDecisionsButtonSendsOnePromptInBothHarnesses() throws {
        let command = try #require(CapturePlugin.files.first { $0.path == "plugins/akit/commands/decide.md" })
        #expect(command.text.hasPrefix("---\ndescription: Save this session's decisions") && command.text.contains("disable-model-invocation: true\n---\n"))
        #expect(command.text.hasSuffix("\n\n" + CapturePlugin.decidePrompt + "\n"))
        #expect(CapturePlugin.decidePrompt.contains("akit kb decide FOLDER --stdin --json"))
        let pi = CaptureInstaller.piExtensionText
        let literal = try #require(pi.split(separator: "\n").first { $0.hasPrefix("const DECIDE = ") }?.dropFirst("const DECIDE = ".count).dropLast())
        #expect(try JSONDecoder().decode(String.self, from: Data(literal.utf8)) == CapturePlugin.decidePrompt)
        #expect(pi.contains(#"pi.registerCommand("decide", {"#) && pi.contains(#"pi.registerShortcut("alt+k", {"#))
        #expect(pi.contains(#"pi.sendUserMessage(DECIDE, { deliverAs: "followUp" })"#))
    }

    /// Runs one of the plugin's hook scripts with `input` on stdin, HOME = the fake home and only
    /// the system folders on PATH, so akit is found in ~/.local/bin or not at all.
    func hook(_ name: String, _ input: Data) async throws -> ProcessRunner.Result {
        let file = try #require(CapturePlugin.files.first { $0.path == "plugins/akit/hooks/\(name)" })
        let script = try write("plugin/\(name)", file.text)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        let result = await ProcessRunner.run(URL(filePath: "/bin/sh"), arguments: ["-c", #"printf '%s' "$IN" | "$HOOK""#],
                                             environment: ["HOME": home.path, "PATH": "/usr/bin:/bin",
                                                           "IN": String(decoding: input, as: UTF8.self), "HOOK": script.path],
                                             timeout: 20)
        return try #require(result)
    }

    @Test func hookScriptsSaveWarnAndGiveTheAgentTheNote() async throws {
        let akit = try #require(CaptureTests.akitBinary, "build the akit product first (swift build)")
        try fm.createDirectory(at: home.appending(path: ".local/bin"), withIntermediateDirectories: true)
        let input = try json(["session_id": "h1", "cwd": "/", "compact_summary": "Hook summary"])

        // Without akit: silent, 0, nothing written.
        let missing = try await hook("compact-save.sh", input)
        #expect(missing.succeeded && missing.output.isEmpty && !fm.fileExists(atPath: home.appending(path: ".pi").path))

        try fm.createSymbolicLink(at: home.appending(path: ".local/bin/akit"), withDestinationURL: akit)
        let saved = try await hook("compact-save.sh", input)
        #expect(saved.succeeded && saved.output.isEmpty, "\(saved)")
        #expect(try read(home.appending(path: ".pi/plans/h1-compact/COMPACT.md")).contains("Hook summary"))

        // Saving fails: exit 1 with the one reason, which Claude Code shows the person.
        let failed = try await hook("compact-save.sh", try json(["session_id": "h1", "cwd": "/"]))
        #expect(failed.status == 1 && failed.output.trimmingCharacters(in: .whitespacesAndNewlines)
                == "akit compact-save: the harness gave no summary to save", "\(failed)")

        let note = try await hook("compact-note.sh", try json(["session_id": "h1", "cwd": "/", "source": "compact"]))
        #expect(note.succeeded && note.output.hasPrefix("AKit: this session was compacted"), "\(note)")
        let broken = try await hook("compact-note.sh", Data("not json".utf8))
        #expect(broken.succeeded && broken.output.isEmpty, "\(broken)")

        let instructions = try await hook("compact-instructions.sh", Data())
        #expect(instructions.succeeded && instructions.output.contains("checks and tests that were run"))
    }
}
