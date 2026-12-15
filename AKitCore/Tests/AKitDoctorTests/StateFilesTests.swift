import Foundation
import Testing
@testable import AKitDoctor

/// The files of AKit's state that `akit doctor` reads, in a temporary fake home.
struct StateFilesTests {
    let home: URL
    let fm = FileManager.default

    init() throws {
        home = fm.temporaryDirectory.appending(path: "akit-state-files-\(UUID().uuidString)")
        try fm.createDirectory(at: home, withIntermediateDirectories: true)
    }

    var records: URL { home.appending(path: ".akit/registry/projects") }

    func write(_ path: String, _ text: String) throws {
        let url = home.appending(path: path)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func check() -> StateFiles.Result {
        StateFiles.check(home: home, projectRecords: records)
    }

    @Test func filesThatDontParseAreNamed() throws {
        try write(".akit/skills-lock.json", #"{"entries": []}"#)
        try write(".akit/mcp-off.json", #"{"projects": ["#)
        try write(".akit/registry/projects/github.com/me/app/answers.json", "")
        try write(".akit/registry/projects/github.com/me/app/lock.json", "{}")
        // A merge in the brain left its markers.
        try write(".akit/registry/projects/github.com/me/other/lock.json", "<<<<<<< HEAD\n{}\n=======\n{}\n>>>>>>> theirs\n")
        let result = check()
        #expect(result.checked == 5)
        #expect(result.problems == [
            StateFiles.Problem(file: home.appending(path: ".akit/mcp-off.json"), kind: .notJSON("Unexpected end of file")),
            StateFiles.Problem(file: records.appending(path: "github.com/me/app/answers.json"), kind: .notJSON("Unexpected end of file")),
            StateFiles.Problem(file: records.appending(path: "github.com/me/other/lock.json"),
                               kind: .notJSON("Unexpected character '<' around line 1, column 1.")),
        ])
    }

    /// What the readers' decoders take is no problem, even where `JSONSerialization` refuses it.
    @Test func whatTheReadersAcceptPasses() throws {
        try write(".akit/harnesses.json", #"[{"id": "x", "note": "\ud800", "size": 1e400, "trailing": 1,}]"#)
        try write(".akit/local/backup.json", "\u{FEFF}{\"enabled\": false}\n")
        let result = check()
        #expect(result.checked == 2)
        #expect(result.problems.isEmpty)
    }

    @Test func linesThatDontParseAreCounted() throws {
        // Four lines, two bad; an empty line doesn't count, nor a last line a send is still writing.
        try write(".akit/lab/analysis/sends.jsonl", "{\"run\": \"a\"}\n{\"run\": \nnot json\n\n{\"run\": \"b\"}\n{\"run\": \"c")
        let result = check()
        #expect(result.checked == 1)
        #expect(result.problems == [StateFiles.Problem(file: home.appending(path: ".akit/lab/analysis/sends.jsonl"), kind: .badLines(2, of: 4))])
        try write(".akit/lab/analysis/sends.jsonl", "{\"run\": \"a\"}\n{\"run\": \"c")
        #expect(check().problems.isEmpty)
    }

    /// Caches, dismissals, chats, Lab runs: losing one stops nothing, so it isn't read.
    @Test func otherFilesAreNotRead() throws {
        for path in [".akit/cache/mcp-catalog.json", ".akit/mcp-checks.json", ".akit/attention.json", ".akit/local/insights/dismissed.json",
                     ".akit/lab/20261214-211740-14fc/run.json", ".akit/lab/20261214-211740-14fc/state.json",
                     ".akit/local/knowledge-ask/work/chat-1/chat.json", ".akit/local/knowledge-ask/work/chat-1/chat.jsonl",
                     ".akit/registry/projects/github.com/me/app/dismissed.json", ".akit/registry/projects/github.com/me/app/usage/2026-12.json",
                     ".akit/registry/projects/github.com/me/.old/answers.json"] {
            try write(path, "{")
        }
        let result = check()
        #expect(result.checked == 0)
        #expect(result.problems.isEmpty)
    }
}
