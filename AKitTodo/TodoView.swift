import AKitKnowledge
import AppKit
import SwiftUI

/// The Todo window's content: a new-task field, then the tasks by day, newest first as the tab has
/// them. A click on the box ticks a task, a double click on its text edits it (Return keeps, Esc
/// drops), Delete removes the selected one, and an image pasted (⌘V) on a selected task or a file
/// dropped on a task goes under it. Inline Markdown shows as such: **bold**, *italic*, `code`, links.
struct TodoView: View {
    @Environment(TodoModel.self) private var model
    let keepOnTop: (Bool) -> Void
    @State private var draft = ""
    @State private var selection: Int?
    @FocusState private var newTaskFocused: Bool

    private var sections: [KnowledgeTodo.Section] { model.sections.filter { !$0.tasks.isEmpty } }

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Spacer()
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
            .padding(.leading, 60)
            .padding(.trailing, 8)
            .frame(height: 28)
            TextField("New task", text: $draft)
                .textFieldStyle(.roundedBorder)
                .focused($newTaskFocused)
                .onSubmit(add)
                .disabled(model.todo == nil)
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
        .onChange(of: model.focusNewTask) { newTaskFocused = true }
        .onChange(of: model.keepOnTop) { keepOnTop(model.keepOnTop) }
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
                                   description: Text("Type a task above and press Return: it goes into the notebook's Todo tab under today's date."))
        } else {
            List(selection: $selection) {
                ForEach(sections, id: \.tasks.first?.line) { section in
                    Section(Self.title(section.heading)) {
                        ForEach(section.tasks, id: \.line) { task in
                            TaskRow(task: task).tag(task.line)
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

    private var selected: KnowledgeTodo.Task? { sections.flatMap(\.tasks).first { $0.line == selection } }

    private func add() {
        let text = draft.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        model.add(text)
        draft = ""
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
        if let url = (board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL])?.first {
            return imageFile(url)
        }
        guard let tiff = NSImage(pasteboard: board)?.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return nil }
        return (png, "png")
    }

    /// An image file's bytes; nil for any other file.
    static func imageFile(_ url: URL) -> (data: Data, ext: String)? {
        guard KnowledgeNotebook.assetExtensions.contains(url.pathExtension.lowercased()),
              let data = try? Data(contentsOf: url) else { return nil }
        return (data, url.pathExtension)
    }
}

private struct TaskRow: View {
    @Environment(TodoModel.self) private var model
    let task: KnowledgeTodo.Task
    @State private var editing: String?
    @FocusState private var focused: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Button(task.done ? "Mark as Not Done" : "Mark as Done", systemImage: task.done ? "checkmark.square.fill" : "square") {
                model.perform(.setDone(task, !task.done))
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.plain)
            .foregroundStyle(task.done ? Color.accentColor : .secondary)
            VStack(alignment: .leading, spacing: 4) {
                if let editing {
                    TextField("Task", text: Binding(get: { editing }, set: { self.editing = $0 }))
                        .textFieldStyle(.plain)
                        .focused($focused)
                        .onSubmit(save)
                        .onExitCommand { self.editing = nil }
                } else {
                    Text(Self.rendered(task.text))
                        .strikethrough(task.done)
                        .foregroundStyle(task.done ? .secondary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2, perform: edit)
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

    private func edit() {
        editing = task.text
        focused = true
    }

    private func save() {
        if let editing, editing.trimmingCharacters(in: .whitespaces) != task.text { model.perform(.setText(task, editing)) }
        editing = nil
    }

    static func rendered(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
    }
}
