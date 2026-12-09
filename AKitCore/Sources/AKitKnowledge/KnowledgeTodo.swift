import AKitFoundation
import Foundation

/// AKit Todo (docs/design/notebook.md, NB11): one notebook tab as tasks by day, for the small
/// window that writes straight into the notebook. It changes task lines only, so the rest of the
/// tab (notes, other headings, drawings, code) stays byte for byte, and each edit is the
/// notebook's checked save: when the tab changed since it was read (the Notebook screen, Obsidian,
/// `akit notebook`), the edit is made again on the text on disk. A saved edit waits in the commit
/// queue like the Notebook screen's (U2).
public struct KnowledgeTodo: Sendable {
    public typealias Failure = KnowledgeBase.Failure

    /// The tab the window writes to; its first task makes it, opening doesn't.
    public static let defaultTab = "Todo"

    /// A task line (`- [ ] text`, `- [x] text`; any bullet, any indent) and the images on the
    /// deeper lines under it.
    public struct Task: Equatable, Sendable {
        /// Its line (0-based) in the text it was read from.
        public var line: Int
        /// That line as read: an edit finds its task again by it.
        public var source: String
        public var text: String
        public var done: Bool
        /// The links of the images under it (`assets/…`).
        public var images: [String]
    }

    /// The tasks under one `## ` heading (a day: `## 2026-12-09`); `heading` nil: the tasks above
    /// the first one.
    public struct Section: Equatable, Sendable {
        public var heading: String?
        public var tasks: [Task]
    }

    public enum Edit: Equatable, Sendable {
        /// A new open task, the first under today's heading (made when missing).
        case add(String)
        case setDone(Task, Bool)
        case setText(Task, String)
        /// An image under the task, after its others.
        case attach(Task, link: String)
        /// The task and the deeper lines under it; its images stay in `assets/`.
        case remove(Task)
    }

    public let notebook: KnowledgeNotebook
    /// The tab's name as asked; the tab on disk may differ in case.
    public let tab: String

    public init(notebook: KnowledgeNotebook, tab: String = Self.defaultTab) {
        self.notebook = notebook
        self.tab = tab
    }

    /// The tab's sections; empty before its first task.
    public func sections() throws(Failure) -> [Section] {
        guard let tab = notebook.existing(tab) else { return [] }
        return Self.sections(in: try notebook.text(tab))
    }

    /// Makes `edit` on the tab on disk and queues the tab for a commit; returns the new text. A tab
    /// changed meanwhile is read again and the edit made on that, up to 3 times. The first task
    /// makes the tab (one commit, as New Tab…).
    @discardableResult
    public func apply(_ edit: Edit, today: String, env: HarnessEnvironment) async throws(Failure) -> String {
        switch edit {
        case .add(let text), .setText(_, let text):
            let text = text.trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty, !text.contains(where: \.isNewline) else { throw Failure(message: "A task is one line of text.") }
        default: break
        }
        let tab: String
        if let existing = notebook.existing(self.tab) {
            tab = existing
        } else if case .add = edit {
            tab = try await notebook.add(tab: self.tab, env: env)
        } else {
            throw Failure(message: "No notebook tab “\(self.tab)” in \(notebook.base.name).")
        }
        for _ in 0..<3 {
            let old = try notebook.text(tab)
            guard let new = Self.editing(edit, in: old, today: today) else {
                throw Failure(message: "The task is no longer in \(notebook.path(tab)); nothing was written.")
            }
            guard new != old else { return old }
            let saved = try notebook.save(tab, bytes: Data(new.utf8), expectedHash: KnowledgeWrite.hash(Data(old.utf8)))
            guard case .saved = saved.outcome else { continue }
            // A busy queue is no loss: the next sweep queues every changed notebook file.
            KnowledgeCommitQueue(base: notebook.base.root, env: env).enqueue([saved.path])
            return new
        }
        throw Failure(message: "\(notebook.path(tab)) kept changing while AKit Todo wrote it; nothing was written. Try again.")
    }

    /// A pasted or dropped image under `task`: saved in `notebook/assets/` (NB5), linked under the
    /// task, and queued with the tab.
    @discardableResult
    public func attach(_ data: Data, ext: String, to task: Task, today: String, env: HarnessEnvironment) async throws(Failure) -> String {
        let image = try notebook.saveAsset(data, ext: ext, date: today)
        let text = try await apply(.attach(task, link: image.link), today: today, env: env)
        KnowledgeCommitQueue(base: notebook.base.root, env: env).enqueue([image.path])
        return text
    }

    // MARK: - Text (pure)

    /// The tasks of a tab by its `## ` headings, in the text's order. Lines in fenced code are no
    /// tasks or headings.
    public static func sections(in text: String) -> [Section] {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        let code = codeLines(lines)
        var sections: [Section] = []
        for (index, line) in lines.enumerated() where !code.contains(index) {
            if line.hasPrefix("## ") {
                sections.append(Section(heading: line.dropFirst(3).trimmingCharacters(in: .whitespaces), tasks: []))
                continue
            }
            guard let parts = parts(line) else { continue }
            let images = own(index, in: lines).flatMap { lines[$0].matches(of: /!\[[^\]]*\]\(([^)\s]+)[^)]*\)/).map { String($0.output.1) } }
            let task = Task(line: index, source: String(line), text: String(parts.text), done: parts.done, images: images)
            if sections.isEmpty { sections.append(Section(heading: nil, tasks: [])) }
            sections[sections.count - 1].tasks.append(task)
        }
        return sections
    }

    /// The text after `edit`, or nil when its task is gone from it.
    public static func editing(_ edit: Edit, in text: String, today: String) -> String? {
        var lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        switch edit {
        case .add(let task):
            return KnowledgeNotebook.adding("- [ ] \(task.trimmingCharacters(in: .whitespaces))", to: text, under: today)
        case .setDone(let task, let done):
            guard let index = find(task, in: lines), let parts = parts(lines[index]) else { return nil }
            lines[index] = Substring("\(parts.indent)\(parts.bullet) [\(done ? "x" : " ")] \(parts.text)")
        case .setText(let task, let new):
            guard let index = find(task, in: lines), let parts = parts(lines[index]) else { return nil }
            lines[index] = Substring("\(parts.indent)\(parts.bullet) [\(parts.done ? "x" : " ")] \(new.trimmingCharacters(in: .whitespaces))")
        case .attach(let task, let link):
            guard let index = find(task, in: lines), let parts = parts(lines[index]) else { return nil }
            lines.insert(Substring("\(parts.indent)  ![](\(link))"), at: (own(index, in: lines).last ?? index) + 1)
        case .remove(let task):
            guard let index = find(task, in: lines) else { return nil }
            lines.removeSubrange(index...(under(index, in: lines).last ?? index))
        }
        return lines.joined(separator: "\n")
    }

    /// A task line's parts; nil for any other line.
    static func parts(_ line: Substring) -> (indent: Substring, bullet: Character, done: Bool, text: Substring)? {
        let indent = line.prefix { $0 == " " || $0 == "\t" }
        let rest = line.dropFirst(indent.count)
        guard rest.count > 6, let bullet = rest.first, "-*+".contains(bullet) else { return nil }
        let done: Bool
        switch rest.dropFirst().prefix(5) {
        case " [ ] ": done = false
        case " [x] ", " [X] ": done = true
        default: return nil
        }
        return (indent, bullet, done, rest.dropFirst(6))
    }

    /// The task's line now: its old line when it still reads the same, else the nearest line that
    /// does (lines added or removed above it meanwhile).
    static func find(_ task: Task, in lines: [Substring]) -> Int? {
        if task.line < lines.count, lines[task.line] == task.source { return task.line }
        return lines.indices.filter { lines[$0] == task.source }.min { abs($0 - task.line) < abs($1 - task.line) }
    }

    /// The lines that belong to the list item at `index`: the following non-blank lines indented
    /// deeper than it (its images, its subtasks).
    static func under(_ index: Int, in lines: [Substring]) -> [Int] {
        let depth = width(lines[index])
        var found: [Int] = []
        var next = index + 1
        while next < lines.count, !lines[next].allSatisfy(\.isWhitespace), width(lines[next]) > depth {
            found.append(next)
            next += 1
        }
        return found
    }

    /// The task's own lines under it (its images and notes), up to its first subtask.
    static func own(_ index: Int, in lines: [Substring]) -> [Int] {
        Array(under(index, in: lines).prefix { !KnowledgeNotebook.isListItem(lines[$0]) })
    }

    /// A line's indent in columns (a tab is 4).
    static func width(_ line: Substring) -> Int {
        line.prefix { $0 == " " || $0 == "\t" }.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
    }

    /// The lines inside fenced code blocks, their fences included.
    static func codeLines(_ lines: [Substring]) -> Set<Int> {
        var code: Set<Int> = []
        var fence: String?
        for (index, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let open = fence {
                code.insert(index)
                if trimmed.hasPrefix(open) { fence = nil }
            } else if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                fence = String(trimmed.prefix { $0 == trimmed.first })
                code.insert(index)
            }
        }
        return code
    }
}
