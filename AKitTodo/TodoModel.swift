import AKitBrain
import AKitFoundation
import AKitKnowledge
import Foundation
import Observation

/// What the Todo window shows and does: the tab's tasks by day, read again when the window shows
/// and when the file changed (an edit in AKit's Notebook, Obsidian or `akit notebook`; the window
/// looks every 2 s), and each edit written at once through `KnowledgeTodo`, one after another.
@MainActor
@Observable
final class TodoModel {
    private(set) var sections: [KnowledgeTodo.Section] = []
    private(set) var todo: KnowledgeTodo?
    private(set) var loaded = false
    var problem: String?
    /// Raised to put the cursor in the new-task field.
    var focusNewTask = 0
    var keepOnTop = UserDefaults.standard.bool(forKey: "keepOnTop") {
        didSet { UserDefaults.standard.set(keepOnTop, forKey: "keepOnTop") }
    }

    let env = HarnessEnvironment.current
    private var loading: Task<Void, Never>?
    private var lastEdit: Task<Void, Never>?
    /// The tab file's date and size when it was last read.
    private struct Stamp: Equatable {
        var date: Date?
        var size: Int?
    }
    private var seen: Stamp?

    static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static var today: String { dayFormatter.string(from: .now) }

    /// Reads the base, once; an edit asked for meanwhile waits for it. An `akit-todo://add` link that
    /// launched AKit Todo comes before the launch finishes, so an edit starts it too.
    func start() {
        if loading == nil { loading = Task { await load() } }
    }

    /// The base the Knowledge screen opens with (KnowledgeModel.defaultBase): the only one, else the
    /// one named like this Mac's kind, else the first. Commits an earlier run's pending edits.
    private func load() async {
        let home = env.homeDirectory
        let bases = KnowledgeBase.all(home: home)
        let kind = MachineProfile.load(home: home).kind.rawValue
        defer { loaded = true }
        guard let base = bases.count == 1 ? bases[0] : bases.first(where: { $0.name == kind }) ?? bases.first else { return }
        todo = KnowledgeTodo(notebook: KnowledgeNotebook(base: base))
        reload()
        await commit()
    }

    /// Reads the tab again when its file changed since the last read.
    func reload() {
        guard let todo else { return }
        let attributes = (try? FileManager.default.attributesOfItem(atPath: todo.notebook.file(todo.tab).path)) ?? [:]
        let now = Stamp(date: attributes[.modificationDate] as? Date, size: attributes[.size] as? Int)
        guard now != seen else { return }
        seen = now
        do { sections = try todo.sections() } catch { problem = error.message }
    }

    func add(_ text: String) { perform(.add(text)) }

    func perform(_ edit: KnowledgeTodo.Edit) {
        run { todo, today, env throws(KnowledgeBase.Failure) in try await todo.apply(edit, today: today, env: env) }
    }

    func attach(_ data: Data, ext: String, to task: KnowledgeTodo.Task) {
        run { todo, today, env throws(KnowledgeBase.Failure) in try await todo.attach(data, ext: ext, to: task, today: today, env: env) }
    }

    /// Commits what waits in the base's commit queue (the window hid, AKit Todo started).
    func commit() async {
        guard let todo else { return }
        if case .failed(let message) = await KnowledgeCommitQueue(base: todo.notebook.base.root, env: env).flush() {
            problem = "Saved, but not committed: \(message)"
        }
    }

    /// The edits asked for so far are written.
    func settled() async { await lastEdit?.value }

    /// One edit at a time, each on the text the one before left, after the base is read.
    private func run(_ write: @escaping @Sendable (KnowledgeTodo, String, HarnessEnvironment) async throws(KnowledgeBase.Failure) -> String) {
        start()
        let previous = lastEdit, loading = loading, env = env
        lastEdit = Task {
            await previous?.value
            await loading?.value
            guard let todo else {
                problem = "No knowledge base on this Mac: the task was not written."
                return
            }
            do throws(KnowledgeBase.Failure) {
                let text = try await write(todo, Self.today, env)
                sections = KnowledgeTodo.sections(in: text)
                seen = nil
            } catch {
                problem = error.message
                seen = nil
                reload()
            }
        }
    }
}
