import Foundation
import Testing
import AKitBrain
import AKitFoundation
@testable import AKitKnowledge

/// The decisions of a feature (K46) in a temporary fake home: `decisions.md` in the feature's
/// folder, found by a work item's notes, saved at once by `## Topic` blocks.
final class KnowledgeDecisionsTests {
    deinit { try? FileManager.default.removeItem(at: home) }

    let home: URL
    /// 2026-12-14 12:00 UTC.
    let now = Date(timeIntervalSince1970: 1_797_249_600)

    init() throws {
        home = try FakeHome.make("akit-kb-decisions")
    }

    var env: HarnessEnvironment { FakeHome.env(home) }

    func git(_ args: String..., in folder: URL) async throws -> String {
        try await FakeHome.git(args, in: folder, env: env)
    }

    /// A base with the feature folder spikes/withdrawal (the task note of 321325) and the folder
    /// spikes/deps (a note named "322372 design", no task note).
    func makeBase() async throws -> KnowledgeBase {
        let base = try await TemplateBase.base(home: home)
        try await base.newNote(area: "spikes", group: "withdrawal", name: "321325 submit", kind: "task", env: env)
        try base.save(note: "spikes/withdrawal/321325 submit", text: "---\nkind: task\nado: \"321325\"\nstatus: todo\n---\n# (1) COL-321325 — Submit\n")
        try await base.newNote(area: "spikes", group: "deps", name: "322372 design", kind: nil, env: env)
        try await base.commit(["areas/spikes/withdrawal/321325 submit.md"], message: "Edit the task", env: env)
        return base
    }

    @Test func aWorkItemFindsTheFolderOfItsTaskNoteOrOfANoteNamedByIt() async throws {
        let base = try await makeBase()
        #expect(try base.folder(ofWorkItem: "321325") == .init(folder: "spikes/withdrawal", note: "spikes/withdrawal/321325 submit"))
        #expect(try base.folder(ofWorkItem: " 322372 ") == .init(folder: "spikes/deps", note: "spikes/deps/322372 design"))
        for (id, reason) in [("999999", "No note of work item 999999"), ("COL-321325", "not a work item ID")] {
            do { _ = try base.folder(ofWorkItem: id); Issue.record("\(id) was found") } catch {
                #expect(error.message.contains(reason), "\(id): \(error.message)")
            }
        }
        // Notes of one work item in two folders: the folder is given by name instead.
        try await base.newNote(area: "spikes", group: "withdrawal", name: "322372 notes", kind: nil, env: env)
        do { _ = try base.folder(ofWorkItem: "322372"); Issue.record("an ambiguous work item was found") } catch {
            #expect(error.message.contains("several folders (spikes/deps, spikes/withdrawal)"), "\(error.message)")
        }
    }

    @Test func decideMakesTheNoteThenReplacesAddsAndDropsTopics() async throws {
        let base = try await makeBase()
        #expect(try base.decisions(in: "spikes/withdrawal") == .init(folder: "spikes/withdrawal", note: "spikes/withdrawal/decisions",
                                                                     path: "areas/spikes/withdrawal/decisions.md", exists: false, decisions: []))

        let first = try base.planDecisions(in: "areas/spikes/withdrawal/", body: "## Captcha\nThe shared one. Decided by: user.\n\n## Errors\nThe generic page. Decided by: agent.\n", drop: [])
        #expect(first.original == nil && first.note == "spikes/withdrawal/decisions")
        #expect(first.planned == "# Decisions\n\n## Captcha\nThe shared one. Decided by: user.\n\n## Errors\nThe generic page. Decided by: agent.\n")
        #expect(!FileManager.default.fileExists(atPath: base.noteFile(first.note).path)) // a plan writes nothing
        #expect(try await base.saveDecisions(first, env: env, now: now) == nil) // a new note has no backup
        #expect(try await git("log", "-1", "--format=%s", in: base.root) == "Save decisions in spikes/withdrawal")
        #expect(try await git("status", "--porcelain", in: base.root).isEmpty)

        let second = try base.planDecisions(in: "spikes/withdrawal", body: "## Captcha\nNone in v1. Decided by: user.\n\n## Copy\nCzech only.\n", drop: ["Errors"])
        #expect(second.planned == "# Decisions\n\n## Captcha\nNone in v1. Decided by: user.\n\n## Copy\nCzech only.\n")
        let backup = try #require(try await base.saveDecisions(second, env: env, now: now))
        #expect(try Data(contentsOf: backup) == Data(first.planned.utf8))
        #expect(try base.decisions(in: "spikes/withdrawal").decisions == [
            .init(topic: "Captcha", text: "None in v1. Decided by: user."), .init(topic: "Copy", text: "Czech only."),
        ])

        // The same decisions again change nothing and commit nothing.
        let commits = try await git("rev-list", "--count", "HEAD", in: base.root)
        let again = try base.planDecisions(in: "spikes/withdrawal", body: "## Copy\nCzech only.\n", drop: [])
        #expect(!again.changes)
        #expect(try await base.saveDecisions(again, env: env) == nil)
        #expect(try await git("rev-list", "--count", "HEAD", in: base.root) == commits)
    }

    @Test func decideRefusesWhatIsNotTopicBlocks() async throws {
        let base = try await makeBase()
        _ = try await base.saveDecisions(try base.planDecisions(in: "spikes/withdrawal", body: "## Captcha\nNone.\n", drop: []), env: env)
        let refused: [(String, String, [String], String)] = [
            ("spikes/withdrawal", "# Decisions\n\n## Captcha\nAll of it.\n", [], "## Topic blocks only"),
            ("spikes/withdrawal", "---\nkind: note\n---\n## Captcha\nx\n", [], "## Topic blocks only"),
            ("spikes/withdrawal", "Loose line.\n## Captcha\nx\n", [], "## Topic blocks only"),
            ("spikes/withdrawal", "", [], "Nothing to save"),
            ("spikes/withdrawal", "", ["Nope"], "No decision “Nope”"),
            ("spikes/withdrawal", "## Keys\nGITHUB_TOKEN=ghp_abcdefghijklmnopqrstuvwxyz0123456789\n", [], "secret"),
            ("spikes/withdrawal", "## Links\nSee [[nowhere]].\n", [], "Broken link"),
            ("spikes/nope", "## Captcha\nx\n", [], "No folder"),
            ("../spikes", "## Captcha\nx\n", [], "No folder"),
        ]
        for (folder, body, drop, reason) in refused {
            do { _ = try base.planDecisions(in: folder, body: body, drop: drop); Issue.record("\(body) was planned") } catch {
                #expect(error.message.contains(reason), "\(body): \(error.message)")
            }
        }
    }

    @Test func removingTheLastSectionLeavesNoBlankLineAtTheEnd() throws {
        let note = KnowledgeNote(text: "# D\n\n## A\none\n\n## B\ntwo\n")
        #expect(try note.removingSection("B").text == "# D\n\n## A\none\n")
        #expect(try note.removingSection("A").text == "# D\n\n## B\ntwo\n")
        #expect(throws: KnowledgeNote.Failure.self) { try note.removingSection("C") }
    }
}
