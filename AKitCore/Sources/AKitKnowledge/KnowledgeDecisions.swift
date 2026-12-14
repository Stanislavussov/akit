import AKitFoundation
import Foundation

/// The decisions of a feature (K46): `decisions.md` in the folder of its notes
/// (`spikes/<feature>/`), one `## Topic` section per decision. The /decide button of Pi and
/// Claude Code asks the agent to save the session's decisions there at once (`kb decide`); a later
/// session reads them (`kb decisions`) when it starts on the feature.
public enum KnowledgeDecisions {
    /// The note's name in the feature's folder.
    public static let name = "decisions"
    /// The first line of a new decisions note.
    static let title = "# Decisions"

    /// One saved decision: its `## Topic` heading and the text under it.
    public struct Decision: Sendable, Equatable, Encodable {
        public let topic: String
        public let text: String
    }

    /// A folder's decisions note, read now.
    public struct Saved: Sendable, Equatable {
        public let folder: String
        /// The note id (`spikes/x/decisions`) and its base-relative path.
        public let note: String
        public let path: String
        public let exists: Bool
        public let decisions: [Decision]
    }

    /// The folder a work item's notes are in, and the note that ties them.
    public struct WorkItemFolder: Sendable, Equatable {
        public let folder: String
        public let note: String
    }
}

extension KnowledgeBase {
    /// The folder of work item `ado`: where its task note (`ado:` in the frontmatter) is, else
    /// where a note named by the ID is (`322372 decisions and design`). Refused: no such note,
    /// or notes in more than one folder.
    public func folder(ofWorkItem ado: String) throws(Failure) -> KnowledgeDecisions.WorkItemFolder {
        let id = ado.trimmingCharacters(in: .whitespaces)
        guard KnowledgeTask.isID(id) else { throw Failure(message: "“\(ado)” is not a work item ID: digits, like 321325.") }
        let tasks = taskNotes().filter { KnowledgeTask.text($0.note.frontmatter["ado"]) == id }.map(\.entry)
        let matches = tasks.isEmpty ? notesNamed(byWorkItem: id) : tasks
        guard let first = matches.first else {
            throw Failure(message: "No note of work item \(id): no task note with ado: \(id) and no note named “\(id) …”. Ask the user which folder the feature's notes are in.")
        }
        let folders = Set(matches.map { Self.folder(of: $0.id) })
        guard folders.count == 1 else {
            throw Failure(message: "Work item \(id) has notes in several folders (\(folders.sorted().joined(separator: ", "))); give the folder.")
        }
        return .init(folder: Self.folder(of: first.id), note: first.id)
    }

    /// The notes whose file name is the ID or starts with it and a space.
    private func notesNamed(byWorkItem id: String) -> [NoteEntry] {
        ((try? notes()) ?? []).filter { entry in
            let name = entry.id.split(separator: "/").last.map(String.init) ?? ""
            return name == id || name.hasPrefix(id + " ")
        }
    }

    /// `spikes/x/321325 submit` → `spikes/x`.
    public static func folder(of noteID: String) -> String {
        noteID.split(separator: "/").dropLast().joined(separator: "/")
    }

    /// The decisions saved in a folder (`spikes/odstoupeni od smlouvy`), which must exist; none
    /// when it has no decisions note yet.
    public func decisions(in folder: String) throws(Failure) -> KnowledgeDecisions.Saved {
        let folder = try boardFolder(folder)
        let id = folder + "/" + KnowledgeDecisions.name
        let note = KnowledgeNote.load(noteFile(id))
        let decisions = note.map { note in
            note.sections.map { KnowledgeDecisions.Decision(topic: $0.heading, text: note.text[$0.bodyRange].trimmingCharacters(in: .whitespacesAndNewlines)) }
        } ?? []
        return .init(folder: folder, note: id, path: notePath(id), exists: note != nil, decisions: decisions)
    }

    /// What `kb decide` writes (nothing is written): each `## Topic` block of `body` replaces the
    /// saved decision with that heading or is added; each topic of `drop` is removed. A folder
    /// without a decisions note gets one, titled `# Decisions`. The text goes through the checks of
    /// a proposal. Refused: text before the first `##` (a title, frontmatter, loose lines), nothing
    /// to save, a topic to drop that isn't saved, a secret, a broken `[[link]]`.
    public func planDecisions(in folder: String, body: String, drop: [String]) throws(Failure) -> KnowledgeInbox.Plan {
        let saved = try decisions(in: folder)
        let draft = KnowledgeNote(text: body)
        let lead = draft.sections.first.map { draft.text[..<$0.headingRange.lowerBound] } ?? draft.text[...]
        guard lead.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw Failure(message: "Give ## Topic blocks only, each replacing the saved decision with that heading or added: no # title, frontmatter or lines before the first ##.")
        }
        guard !draft.sections.isEmpty || !drop.isEmpty else {
            throw Failure(message: "Nothing to save: give ## Topic blocks (--file F or --stdin) or a topic to remove (--drop TOPIC).")
        }
        let text = saved.exists ? body : KnowledgeDecisions.title + "\n\n" + body
        let proposal = Proposal(id: "", kind: .note, target: saved.note, reason: nil, created: "", author: nil, set: [], body: text)
        let plan = try planAccept(proposal)
        var note = KnowledgeNote(text: plan.planned)
        for topic in drop {
            do { note = try note.removingSection(topic) } catch {
                throw Failure(message: "No decision “\(topic)” in \(saved.note); kb decisions lists the saved ones.")
            }
        }
        return .init(proposal: proposal, note: plan.note, notePath: plan.notePath, original: plan.original, planned: note.text, newArea: false)
    }

    /// Writes planned decisions at once, as `edit` does (pending edits committed first, an
    /// existing note backed up), committed as "Save decisions in FOLDER". Returns the backup.
    @discardableResult
    public func saveDecisions(_ plan: KnowledgeInbox.Plan, env: HarnessEnvironment, now: Date = .now) async throws(Failure) -> URL? {
        try await edit(plan, message: "Save decisions in \(Self.folder(of: plan.note))", env: env, now: now)
    }
}
