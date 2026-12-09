import AKitKnowledge
import AppKit
import SwiftUI

/// The Todo window's content: the notebook's tabs, a new-task field, then the shown tab's tasks by
/// day, newest first as the tab has them. The field takes several lines (NB12): the first is the
/// task, the rest its note; an image pasted or dropped into it goes under the new task. A click on
/// the box ticks a task, a double click on its text edits it with its note (Return keeps, Esc
/// drops), Delete removes the selected one, and an image pasted (⌘V) on a selected task or a file
/// dropped on a task goes under it. Inline Markdown shows as such: **bold**, *italic*, `code`,
/// links; a note's fenced code as code.
struct TodoView: View {
    @Environment(TodoModel.self) private var model
    let keepOnTop: (Bool) -> Void
    @State private var draft = ""
    @State private var draftHeight: CGFloat = 22
    @State private var pending: [PendingImage] = []
    /// The selected task: its tab and line (a line of another tab selects nothing).
    @State private var selection: TaskID?

    struct TaskID: Hashable {
        let tab: String
        let line: Int
    }

    private var sections: [KnowledgeTodo.Section] { model.sections.filter { !$0.tasks.isEmpty } }

    /// An image pasted into the new-task field, waiting for the task.
    struct PendingImage: Identifiable {
        let id = UUID()
        let data: Data
        let ext: String
        let image: NSImage?
    }

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                TabStrip()
                NewTabButton().disabled(model.notebook == nil)
                Spacer(minLength: 4)
                Button("Open in AKit", systemImage: "arrow.up.forward.app") { openInAKit() }
                    .labelStyle(.iconOnly)
                    .help("Open the Todo tab in AKit's Notebook")
                    .disabled(model.todo == nil)
                Toggle("Keep on Top", systemImage: model.keepOnTop ? "pin.fill" : "pin", isOn: $model.keepOnTop)
                    .labelStyle(.iconOnly)
                    .toggleStyle(.button)
                    .help("Keep on Top: the window stays above other apps' windows")
            }
            .buttonStyle(.borderless)
            .padding(.leading, 74)
            .padding(.trailing, 8)
            .frame(height: 28)
            composer
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
            if let problem = model.problem {
                HStack(alignment: .top) {
                    Label(problem, systemImage: "exclamationmark.triangle").textSelection(.enabled)
                    Spacer()
                    Button("Dismiss") { model.problem = nil }
                }
                .font(.callout)
                .padding(8)
                .background(.orange.opacity(0.15))
            }
            Divider()
            content
        }
        .frame(minWidth: 260, minHeight: 200)
        .background(Color(nsColor: .windowBackgroundColor))
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                model.reload()
            }
        }
        .onChange(of: model.keepOnTop) { keepOnTop(model.keepOnTop) }
    }

    /// The new-task field and the images pasted into it.
    private var composer: some View {
        VStack(alignment: .leading, spacing: 6) {
            TaskTextArea(text: $draft, height: $draftHeight, placeholder: "New task", focus: model.focusNewTask,
                         onSubmit: add,
                         onImage: { data, ext in pending.append(PendingImage(data: data, ext: ext, image: NSImage(data: data))) },
                         onProblem: { model.problem = $0 })
                .frame(height: draftHeight)
                .padding(.horizontal, 2)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)))
                .disabled(model.notebook == nil)
                .help("Return adds the task, ⇧Return starts a line of its note. ⌘V or a drop of an image puts it under the task; of a text file (json, js, md, txt …), its text")
            if !pending.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(pending) { image in
                            Group {
                                if let picture = image.image { Image(nsImage: picture).resizable().scaledToFill() } else { Color.secondary.opacity(0.2) }
                            }
                            .frame(width: 44, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .overlay(alignment: .topTrailing) {
                                Button("Remove", systemImage: "xmark.circle.fill") { pending.removeAll { $0.id == image.id } }
                                    .labelStyle(.iconOnly)
                                    .buttonStyle(.plain)
                                    .foregroundStyle(.white, .black.opacity(0.6))
                                    .padding(2)
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if !model.loaded {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if model.todo == nil {
            ContentUnavailableView("No knowledge base", systemImage: "books.vertical",
                                   description: Text("AKit Todo writes into a knowledge base's notebook. Create one in AKit → Knowledge."))
        } else if sections.isEmpty {
            ContentUnavailableView("No tasks", systemImage: "checklist",
                                   description: Text("Type a task above and press Return: it goes into notebook/\(model.tab).md under today's date. ⇧Return starts a note under it."))
        } else {
            List(selection: $selection) {
                ForEach(sections, id: \.tasks.first?.line) { section in
                    Section(Self.title(section.heading)) {
                        ForEach(section.tasks, id: \.line) { task in
                            TaskRow(task: task).tag(TaskID(tab: model.tab, line: task.line))
                        }
                    }
                }
            }
            .listStyle(.inset)
            .onDeleteCommand { if let task = selected { model.perform(.remove(task)) } }
            .onPasteCommand(of: [.image, .fileURL]) { _ in
                if let task = selected, let image = Self.pastedImage() { model.attach(image.data, ext: image.ext, to: task) }
            }
        }
    }

    private var selected: KnowledgeTodo.Task? {
        guard let selection, selection.tab == model.tab else { return nil }
        return sections.flatMap(\.tasks).first { $0.line == selection.line }
    }

    /// Return in the field: the task with its note and images, or why not (the text stays).
    private func add() {
        guard !draft.allSatisfy(\.isWhitespace) || !pending.isEmpty else { return }
        do throws(KnowledgeBase.Failure) {
            try KnowledgeTodo.check(draft)
        } catch {
            model.problem = error.message
            return
        }
        model.add(draft, images: pending.map { ($0.data, $0.ext) })
        draft = ""
        pending = []
    }

    private func openInAKit() {
        guard let tab = model.todo?.tab.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "akit://notebook/\(tab)") else { return }
        NSWorkspace.shared.open(url)
    }

    /// A day's heading as words (Today, Yesterday, Mon 7 Dec); any other heading as it is.
    static func title(_ heading: String?) -> String {
        guard let heading else { return "Tasks" }
        guard KnowledgeWorkLog.isDate(heading), let date = TodoModel.dayFormatter.date(from: heading) else { return heading }
        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    /// The image on the clipboard: an image file's bytes, else any image as PNG (a screenshot).
    static func pastedImage() -> (data: Data, ext: String)? {
        let board = NSPasteboard.general
        if let url = Pasted.files(board).first { return imageFile(url) }
        return Pasted.image(board, besideText: true)
    }

    /// An image file's bytes; nil for any other file.
    static func imageFile(_ url: URL) -> (data: Data, ext: String)? {
        guard KnowledgeNotebook.assetExtensions.contains(url.pathExtension.lowercased()),
              let data = try? Data(contentsOf: url) else { return nil }
        return (data, url.pathExtension)
    }
}

/// The notebook's tabs: a click shows one (its tasks, and new ones go into it).
private struct TabStrip: View {
    @Environment(TodoModel.self) private var model

    var body: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(model.tabs, id: \.self) { tab in
                        Button(tab) { model.select(tab) }
                            .buttonStyle(.plain)
                            .lineLimit(1)
                            .font(.callout)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(tab == model.tab ? Color.accentColor.opacity(0.15) : .clear, in: RoundedRectangle(cornerRadius: 5))
                            .accessibilityAddTraits(tab == model.tab ? .isSelected : [])
                            .help("notebook/\(tab).md")
                            .id(tab)
                    }
                }
            }
            .onAppear { reader.scrollTo(model.tab) }
            .onChange(of: model.tab) { reader.scrollTo(model.tab) }
        }
    }
}

/// New Tab…: a tab's name, as the Notebook's New Tab…; the tab is committed at once and shown.
private struct NewTabButton: View {
    @Environment(TodoModel.self) private var model
    @State private var shown = false
    @State private var name = ""
    @State private var working = false

    var body: some View {
        Button("New Tab…", systemImage: "plus") {
            name = ""
            shown = true
        }
        .labelStyle(.iconOnly)
        .help("Add a tab: a new Markdown file in the notebook folder, committed at once")
        .popover(isPresented: $shown, arrowEdge: .bottom) {
            let trimmed = name.trimmingCharacters(in: .whitespaces)
            let problem: String? = trimmed.isEmpty ? nil : { () -> String? in
                do throws(KnowledgeBase.Failure) { _ = try KnowledgeNotebook.checkedName(trimmed); return nil } catch { return error.message }
            }()
            VStack(alignment: .leading, spacing: 10) {
                Text("New Tab").font(.headline)
                TextField(text: $name, prompt: Text("Plans")) { Text("Name") }
                    .frame(width: 220)
                    .onSubmit(add)
                if let problem {
                    Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(.orange).font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(width: 220, alignment: .leading)
                }
                HStack {
                    Spacer()
                    Button("Cancel", role: .cancel) { shown = false }
                    Button("Add Tab", action: add)
                        .keyboardShortcut(.defaultAction)
                        .disabled(trimmed.isEmpty || problem != nil || working)
                }
            }
            .padding(14)
        }
    }

    private func add() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !working else { return }
        working = true
        Task {
            if await model.addTab(trimmed) { shown = false }
            working = false
        }
    }
}

private struct TaskRow: View {
    @Environment(TodoModel.self) private var model
    let task: KnowledgeTodo.Task
    @State private var editing: String?
    @State private var editHeight: CGFloat = 22

    /// The text an edit starts from: the task's line, then its note.
    private var full: String { task.note.isEmpty ? task.text : "\(task.text)\n\(task.note)" }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Button(task.done ? "Mark as Not Done" : "Mark as Done", systemImage: task.done ? "checkmark.square.fill" : "square") {
                model.perform(.setDone(task, !task.done))
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .foregroundStyle(task.done ? Color.accentColor : .secondary)
            VStack(alignment: .leading, spacing: 4) {
                if editing != nil {
                    TaskTextArea(text: Binding(get: { editing ?? "" }, set: { editing = $0 }), height: $editHeight, placeholder: "Task",
                                 onSubmit: save, onCancel: { editing = nil },
                                 onImage: { data, ext in model.attach(data, ext: ext, to: task) },
                                 onProblem: { model.problem = $0 })
                        .frame(height: editHeight)
                        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 4))
                } else {
                    Text(Self.rendered(task.text))
                        .strikethrough(task.done)
                        .foregroundStyle(task.done ? .secondary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2, perform: edit)
                    if !task.note.isEmpty { NoteView(note: task.note) }
                }
                ForEach(task.images, id: \.self) { link in
                    if let file = model.todo?.notebook.asset(link), let image = NSImage(contentsOf: file) {
                        Image(nsImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 220, maxHeight: 90, alignment: .leading)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .onTapGesture(count: 2) { NSWorkspace.shared.open(file) }
                            .help("Double-click to open the image")
                    }
                }
            }
        }
        .padding(.vertical, 1)
        .dropDestination(for: URL.self) { urls, _ in
            let images = urls.compactMap(TodoView.imageFile)
            for image in images { model.attach(image.data, ext: image.ext, to: task) }
            return !images.isEmpty
        }
        .contextMenu {
            Button("Edit", action: edit)
            Button("Delete", role: .destructive) { model.perform(.remove(task)) }
        }
    }

    private func edit() { editing = full }

    /// Return in the edit: the task's line and note as typed, or why not (the edit stays open).
    private func save() {
        guard let editing else { return }
        if editing != full {
            do throws(KnowledgeBase.Failure) {
                try KnowledgeTodo.check(editing)
            } catch {
                model.problem = error.message
                return
            }
            model.perform(.setText(task, editing))
        }
        self.editing = nil
    }

    static func rendered(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
    }
}

/// A task's note under it: its text with inline Markdown, its fenced code in a monospaced box (the
/// first 12 lines; Show All shows the rest).
private struct NoteView: View {
    let note: String

    enum Block {
        case text(String)
        case code(String)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(Self.blocks(note).enumerated()), id: \.offset) { _, block in
                switch block {
                case .text(let text):
                    Text(Self.styled(text))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                case .code(let code):
                    CodeBlock(code: code)
                }
            }
        }
    }

    /// A text of the note with inline Markdown; a heading line (`## Why`) in bold, without its `#`.
    static func styled(_ text: String) -> AttributedString {
        var result = AttributedString()
        for (index, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            if index > 0 { result += AttributedString("\n") }
            if let heading = line.wholeMatch(of: /#{1,6}\s+(.*)/)?.output.1 {
                var part = TaskRow.rendered(String(heading))
                part.font = .callout.weight(.semibold)
                result += part
            } else {
                result += TaskRow.rendered(String(line))
            }
        }
        return result
    }

    /// The note's text and fenced code, in order; blank lines around a text left out.
    static func blocks(_ note: String) -> [Block] {
        var blocks: [Block] = []
        var text: [Substring] = []
        var code: [Substring]?
        var fence = ""
        func flush() {
            let lines = text.drop { $0.allSatisfy(\.isWhitespace) }.reversed().drop { $0.allSatisfy(\.isWhitespace) }.reversed()
            if !lines.isEmpty { blocks.append(.text(lines.joined(separator: "\n"))) }
            text = []
        }
        for line in note.split(separator: "\n", omittingEmptySubsequences: false) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let open = code {
                if trimmed.hasPrefix(fence), trimmed.allSatisfy({ $0 == fence.first }) {
                    blocks.append(.code(open.joined(separator: "\n")))
                    code = nil
                } else {
                    code = open + [line]
                }
            } else if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                flush()
                fence = String(trimmed.prefix { $0 == trimmed.first })
                code = []
            } else {
                text.append(line)
            }
        }
        flush()
        if let open = code { blocks.append(.code(open.joined(separator: "\n"))) }
        return blocks
    }
}

private struct CodeBlock: View {
    let code: String
    @State private var expanded = false
    static let shownLines = 12

    var body: some View {
        let lines = code.split(separator: "\n", omittingEmptySubsequences: false)
        VStack(alignment: .leading, spacing: 2) {
            Text(expanded ? code : lines.prefix(Self.shownLines).joined(separator: "\n"))
                .font(.caption.monospaced())
                .textSelection(.enabled)
                // A selectable text in a list keeps to one line without it.
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(6)
                .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 4))
            if lines.count > Self.shownLines {
                Button(expanded ? "Show Less" : "Show All \(lines.count) Lines") { expanded.toggle() }
                    .buttonStyle(.link)
                    .font(.caption)
            }
        }
    }
}
