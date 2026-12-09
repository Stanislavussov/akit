import Foundation
import Testing
import AKitFoundation
@testable import AKitKnowledge

/// AKit Todo's tab (docs/design/notebook.md, NB11, NB12): tasks by day with their notes and
/// images, edits of task lines only, and every edit in the notebook's file and the commit queue.
final class KnowledgeTodoTests {
    deinit { try? FileManager.default.removeItem(at: home) }

    let home: URL
    init() throws { home = try FakeHome.make("akit-kb-todo") }
    var env: HarnessEnvironment { FakeHome.env(home) }

    func todo() async throws -> KnowledgeTodo { KnowledgeTodo(notebook: KnowledgeNotebook(base: try await TemplateBase.base(home: home))) }

    static let tab = """
        # Todo

        - [ ] loose one

        ## 2026-12-09

        - [ ] fix the login bug
          ![](assets/2026-12-09-1a2b3c4d.png)
          - [x] find the request
            ![](assets/sub.png)
        - [x] **retro**

        ```
        - [ ] not a task
        ## not a heading
        ```

        ## Someday

        * [X] read the book
        notes stay as they are

        """

    @Test func tasksAreReadByHeadingWithTheirOwnImages() {
        let sections = KnowledgeTodo.sections(in: Self.tab)
        #expect(sections.map(\.heading) == [nil, "2026-12-09", "Someday"])
        #expect(sections.map { $0.tasks.map(\.text) } == [["loose one"], ["fix the login bug", "find the request", "**retro**"], ["read the book"]])
        let bug = sections[1].tasks[0]
        #expect(bug.line == 6 && !bug.done && bug.source == "- [ ] fix the login bug")
        // The subtask's image is the subtask's, not its parent's.
        #expect(bug.images == ["assets/2026-12-09-1a2b3c4d.png"])
        #expect(sections[1].tasks[1].images == ["assets/sub.png"])
        #expect(sections[1].tasks[1].done && sections[2].tasks[0].done)
        #expect(KnowledgeTodo.sections(in: "").isEmpty)
    }

    @Test func editsChangeTheirTaskLinesOnly() throws {
        let tasks = KnowledgeTodo.sections(in: Self.tab).flatMap(\.tasks)
        let bug = tasks[1], retro = tasks[3]
        func lines(_ text: String?) throws -> [String] { try #require(text).components(separatedBy: "\n") }
        let original = Self.tab.components(separatedBy: "\n")

        var expected = original
        expected[6] = "- [x] fix the login bug"
        #expect(try lines(KnowledgeTodo.editing(.setDone(bug, true), in: Self.tab, today: "2026-12-09")) == expected)

        expected = original
        expected[10] = "- [x] **retro** and notes"
        #expect(try lines(KnowledgeTodo.editing(.setText(retro, " **retro** and notes "), in: Self.tab, today: "2026-12-09")) == expected)

        // A new image goes after the task's images, before its subtask.
        expected = original
        expected.insert("  ![](assets/new.png)", at: 8)
        #expect(try lines(KnowledgeTodo.editing(.attach(bug, link: "assets/new.png"), in: Self.tab, today: "2026-12-09")) == expected)

        // The task goes with everything under it.
        expected = original
        expected.removeSubrange(6...9)
        #expect(try lines(KnowledgeTodo.editing(.remove(bug), in: Self.tab, today: "2026-12-09")) == expected)

        // A new task is the first under today's heading, made under the title when missing (as
        // the Notebook's Today).
        expected = original
        expected.insert("- [ ] call Jana", at: 6)
        #expect(try lines(KnowledgeTodo.editing(.add("call Jana"), in: Self.tab, today: "2026-12-09")) == expected)
        let tomorrow = try lines(KnowledgeTodo.editing(.add("plan"), in: Self.tab, today: "2026-12-10"))
        #expect(Array(tomorrow.prefix(5)) == ["# Todo", "", "## 2026-12-10", "", "- [ ] plan"])
        #expect(Array(tomorrow.dropFirst(5)) == Array(original.dropFirst(2)))
    }

    @Test func anEditFindsItsTaskAfterOtherChangesAndNothingWhenItIsGone() throws {
        let bug = KnowledgeTodo.sections(in: Self.tab).flatMap(\.tasks)[1]
        // Obsidian added a line above: the task moved one line down.
        let moved = "- [ ] from Obsidian\n" + Self.tab
        let ticked = try #require(KnowledgeTodo.editing(.setDone(bug, true), in: moved, today: "2026-12-09"))
        #expect(ticked.components(separatedBy: "\n")[7] == "- [x] fix the login bug")
        #expect(ticked.hasPrefix("- [ ] from Obsidian\n"))
        // The Notebook renamed it meanwhile: no guess, no write.
        let renamed = Self.tab.replacingOccurrences(of: "fix the login bug", with: "fix the logout bug")
        #expect(KnowledgeTodo.editing(.setDone(bug, true), in: renamed, today: "2026-12-09") == nil)
    }

    @Test func aTaskIsWrittenIntoTheNotebookQueuedAndCommitted() async throws {
        let todo = try await todo()
        let book = todo.notebook
        // Opening writes nothing: no tab before the first task.
        #expect(try todo.sections().isEmpty)
        #expect(!book.tabs().contains("Todo"))

        try await todo.apply(.add("fix the login bug"), today: "2026-12-09", env: env)
        #expect(book.tabs().contains("Todo"))
        // The Notebook screen and `akit notebook show Todo` read the same file.
        #expect(try book.text("Todo") == "## 2026-12-09\n\n- [ ] fix the login bug\n")
        let queue = KnowledgeCommitQueue(base: book.base.root, env: env)
        #expect(queue.pending() == ["notebook/Todo.md"])

        let task = try #require(try todo.sections().first?.tasks.first)
        try await todo.attach(Data("png".utf8), ext: "png", to: task, today: "2026-12-09", env: env)
        try await todo.apply(.setDone(task, true), today: "2026-12-09", env: env)
        let image = try #require(try todo.sections().first?.tasks.first?.images.first)
        #expect(image.hasPrefix("assets/2026-12-09-") && FileWalk.isRegularFile(book.folder.appending(path: image)))
        #expect(try book.text("Todo") == "## 2026-12-09\n\n- [x] fix the login bug\n  ![](\(image))\n")

        #expect(await queue.flush() == .committed(["notebook/Todo.md", "notebook/\(image)"]))
        let log = try await FakeHome.git(["log", "--format=%s", "-2"], in: book.base.root, env: env)
        #expect(log.components(separatedBy: "\n").prefix(2) == ["Edit notebook: Todo, \(image)", "Add notebook tab Todo"])
    }

    @Test func anEditAfterAnOutsideChangeKeepsBoth() async throws {
        let todo = try await todo()
        let book = todo.notebook
        try await todo.apply(.add("fix the login bug"), today: "2026-12-09", env: env)
        let task = try #require(try todo.sections().first?.tasks.first)
        // `akit notebook add` (or Obsidian) writes while the window shows the old text.
        try await book.append("from the terminal", to: "Todo", task: true, today: "2026-12-09", env: env)

        try await todo.apply(.setDone(task, true), today: "2026-12-09", env: env)
        #expect(try book.text("Todo") == "## 2026-12-09\n\n- [ ] from the terminal\n- [x] fix the login bug\n")

        // Deleted outside: the edit is refused and the file stays as it is.
        let gone = try book.text("Todo").replacingOccurrences(of: "- [x] fix the login bug\n", with: "")
        try Data(gone.utf8).write(to: book.file("Todo"))
        await #expect(throws: KnowledgeBase.Failure.self) { try await todo.apply(.setText(task, "x"), today: "2026-12-09", env: self.env) }
        #expect(try book.text("Todo") == gone)
    }

    static let noted = """
        ## 2026-12-09

        - [ ] check the config
          it fails on start:

          ```json
          {"port": 80}

          - not a subtask
          ```
          ![](assets/a.png)
          - [ ] ask ops
        - [ ] next

        """

    @Test func theLinesUnderATaskAreItsNoteWithBlankLinesAndCode() throws {
        let tasks = KnowledgeTodo.sections(in: Self.noted).flatMap(\.tasks)
        #expect(tasks.map(\.text) == ["check the config", "ask ops", "next"])
        #expect(tasks[0].note == "it fails on start:\n\n```json\n{\"port\": 80}\n\n- not a subtask\n```")
        #expect(tasks[0].images == ["assets/a.png"])
        #expect(tasks[1].note.isEmpty && tasks[2].note.isEmpty)
        func lines(_ text: String?) throws -> [String] { try #require(text).components(separatedBy: "\n") }
        let original = Self.noted.components(separatedBy: "\n")

        // The first line is the task, the rest its note; the image stays after the new note.
        var expected = original
        expected.replaceSubrange(2...10, with: ["- [ ] check the config file", "  only this one", "  ![](assets/a.png)"])
        #expect(try lines(KnowledgeTodo.editing(.setText(tasks[0], "check the config file\n\nonly this one\n"), in: Self.noted, today: "2026-12-09")) == expected)

        // Removed with its note, code, image and subtask.
        expected = original
        expected.removeSubrange(2...11)
        #expect(try lines(KnowledgeTodo.editing(.remove(tasks[0]), in: Self.noted, today: "2026-12-09")) == expected)

        // A new task with a note and an image reads back the same.
        let typed = "call Jana\n\nabout the *ADR*\n```sh\nls -la\n\n```\n"
        let added = try #require(KnowledgeTodo.editing(.add(typed, images: ["assets/b.png"]), in: Self.noted, today: "2026-12-09"))
        expected = original
        expected.insert(contentsOf: ["- [ ] call Jana", "  about the *ADR*", "  ```sh", "  ls -la", "", "  ```", "  ![](assets/b.png)"], at: 2)
        #expect(added.components(separatedBy: "\n") == expected)
        let call = try #require(KnowledgeTodo.sections(in: added).first?.tasks.first)
        #expect(call.text == "call Jana" && call.note == "about the *ADR*\n```sh\nls -la\n\n```" && call.images == ["assets/b.png"])
    }

    @Test func aTaskWithPastedImagesIsWrittenWithThemAndQueued() async throws {
        let todo = try await todo()
        try await todo.add("fix the login bug\nsee the log", images: [(Data("png".utf8), "png")], today: "2026-12-09", env: env)
        let task = try #require(try todo.sections().first?.tasks.first)
        let image = try #require(task.images.first)
        #expect(try todo.notebook.text("Todo") == "## 2026-12-09\n\n- [ ] fix the login bug\n  see the log\n  ![](\(image))\n")
        #expect(KnowledgeCommitQueue(base: todo.notebook.base.root, env: env).pending() == ["notebook/Todo.md", "notebook/\(image)"])
        // No task in the first line: nothing is saved, not even the image.
        await #expect(throws: KnowledgeBase.Failure.self) {
            try await todo.add("\n```json\n{}\n```", images: [(Data("png".utf8), "png")], today: "2026-12-09", env: self.env)
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: todo.notebook.assetsFolder.path).count == 1)
    }

    @Test func theFirstLineIsTheTaskAndEditsNeedTheTab() async throws {
        let todo = try await todo()
        await #expect(throws: KnowledgeBase.Failure.self) { try await todo.apply(.add("  "), today: "2026-12-09", env: self.env) }
        await #expect(throws: KnowledgeBase.Failure.self) { try await todo.apply(.add(" \nb"), today: "2026-12-09", env: self.env) }
        await #expect(throws: KnowledgeBase.Failure.self) { try await todo.apply(.add("```js\nb\n```"), today: "2026-12-09", env: self.env) }
        let task = KnowledgeTodo.Task(line: 0, source: "- [ ] a", text: "a", done: false, images: [])
        await #expect(throws: KnowledgeBase.Failure.self) { try await todo.apply(.setDone(task, true), today: "2026-12-09", env: self.env) }
        #expect(!todo.notebook.tabs().contains("Todo"))
    }
}
