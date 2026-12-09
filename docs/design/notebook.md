# Notebook: short notes, plans and to-dos in the knowledge base

Status: built 2026-10-25, steps 0–3 (asked by the user). Decided with the user: the files live in
the knowledge base, the tabs are the user's own (no tab per project), and the scope is wider than a
to-do list: short notes, plans and "what I did today". NB9 decided: no (the default). Later: broken
`[[links]]` greyed (NB6), unused images in Lint (NB5). NB11 (AKit Todo, the `Todo` tab in a small
window apart from AKit): built 2026-12-09, step 4. NB12 (its tabs, notes and pastes): built
2026-12-09, step 5.

Code: `KnowledgeNotebook` (AKitKnowledge: tabs, checked saves, images, the text edits of
`akit notebook`), `AKit/Notebook/` (screen, model, editor view), `web/notebook/` (page, bridge,
bundled editor), `tools/notebook-editor/editor.js` + `tools/build-notebook-editor.sh` (the bundle:
Crepe 7.22.3 and AKit's Markdown fixes, built with esbuild from a locked npm install),
`AKitCommandLine/NotebookCommand.swift`. AKit Todo (NB11): `KnowledgeTodo` (AKitKnowledge: tasks by
day, task-line edits, notes), `AKitTodo/` (the app; `TaskTextArea.swift`: the several-line field
and what a paste brings), `AKit/Notebook/TodoHelper.swift` (Todo Window).

## Spike 0: what Crepe keeps

Round-trip of test files in WebKit (the editor's own Markdown after loading, no edit):

| Kept byte for byte | Rewritten (only on an edit) |
|---|---|
| headings, `-` lists, nested task lists, ordered `1.` lists, tables, fenced code, quotes, `---`, bold, italic, inline code, links, `[[links]]` and `[[a\|b]]`, frontmatter | `*` and `+` bullets → `-` (Crepe's default `*` is set to `-`); two trailing spaces → `\`; `1)` → `1.`; an image's alt text → `![](…)` (Crepe keeps its size ratio there) |

AKit's fixes in `editor.js`: `bullet: "-"` and `rule: "-"` for remark; `\[\[` unescaped; the
ratio alt text dropped; an empty paragraph (`<br />`) dropped; frontmatter split off before the
editor and put back on save. Bundle: 2.4 MB script, 36 KB style sheet (CodeMirror languages
included; LaTeX and AI features left out). Go.

## Goal

One place in AKit for the small text of a working day, pleasant to read and quick to write:
check boxes that tick with a click, pasted images, links, headings, tables. The files stay plain
Markdown, so Obsidian and any editor read them, and they sit in the knowledge base next to the
notes about systems.

Not a task manager: no due dates, reminders, assignees or sync with Jira or Things.

## Decisions

| # | Topic | Decision |
|---|---|---|
| NB1 | Where | In the world's knowledge base, in `notebook/` beside `areas/` (not in it: these are no notes about systems, `kb search` and lint leave them out until NB9 says otherwise). Images in `notebook/assets/`. The base's git keeps the history; the commit queue commits edits in batches as for notes (U2) |
| NB2 | Tabs | The user's own: one Markdown file per tab, `notebook/<Tab name>.md`. New Tab…, Rename… (renames the file, one commit), Delete… (to the Trash, one commit), drag to reorder (order in `notebook/.tabs.json`, AKit's own file). A new base starts with one tab, `Inbox` |
| NB3 | Editor | [Milkdown Crepe](https://github.com/Milkdown/milkdown) (MIT; v7.22.3, 2026-10-10), bundled offline in the app like Excalidraw (`web/notebook/vendor`, served through `akit-web://`). Markdown-native (ProseMirror + remark): the document is the Markdown, not HTML turned back into it. It has GFM task lists (a click ticks `- [ ]` → `- [x]`), an image block with an upload hook, link tooltips, tables, code blocks, a toolbar and a `/` block menu, and a read-only mode. Checked in its source (`packages/crepe/src/feature`: list-item, image-block, link-tooltip, table, toolbar, block-edit, code-mirror) |
| NB4 | Saving | As maps (N4, N5): opening never writes; an edit posts the editor's Markdown 800 ms after the last key; AKit writes it with the hash check (`saveChecked`); a file changed outside (Obsidian) while open asks Reload / Keep Mine. Crepe may rewrite Markdown it didn't write (`*` lists become `-`, spacing): only on an edit, never on open; spike 0 measures how much |
| NB5 | Images | A pasted or dropped image goes to Crepe's `onUpload`, which hands the bytes to AKit: saved as `notebook/assets/<date>-<short hash>.<ext>` (the same image twice is one file), the Markdown gets `![](assets/…)`. `proxyDomURL` shows it through `akit-web://`. Deleting the image from the text leaves the file; Lint (later) lists unused assets |
| NB6 | Links | ⌘-click: `https://…` opens in the default browser; `[[note]]` resolves like a note's link (K-links) and opens the note on the Knowledge screen (a plain click places the cursor). Later: a broken one grey |
| NB7 | Today | A **Today** button puts a `## 2026-10-25` heading at the top of the tab in view (once a day; the cursor goes under it). That is the "what I did today" log: one tab, newest day first, no file per day |
| NB8 | Agents | `akit notebook` reads and appends, like the rest of AKit (everything through akit): `tabs`, `show TAB`, `add TAB TEXT [--task] [--today]` (a line, or `- [ ] TEXT`, at the top or under today's heading), `done TAB TEXT` (ticks the first open task that matches). Agents may run `tabs`, `show` and `add` only when the user asked in the session; nothing else writes. The `/akit-context` skill lists them (knowledge.md K28) |
| NB10 | Drawings | Asked by the user while building: Draw… opens the maps' Excalidraw canvas in a sheet; Done writes `notebook/drawings/<date>-<6 hex>.excalidraw` and its picture `….excalidraw.svg` (Excalidraw's `exportToSvg`) and puts `![](drawings/….excalidraw.svg)` after the cursor's block. A plain image, so Obsidian and GitHub show it. A double click on the picture opens the drawing again (hash check on the scene). Nothing is written while drawing |
| NB9 | Search | No: `kb search`, lint and `kb context` leave the notebook out; a card about systems shouldn't fill with to-dos. Agents read it with `akit notebook` |
| NB11 | AKit Todo | Asked by the user 2026-12-09: a light to-do window apart from AKit ("without the heavy AKit"), opened by a hotkey, Raycast or a small floating button, that writes into the notebook. `AKit Todo.app` (target `AKitTodo`, in AKit's `Contents/Library/LoginItems`): its own process, LSUIElement, no WebKit. It shows the `Todo` tab's tasks as native rows under their `## YYYY-MM-DD` headings (Today, Yesterday, a date; newest first, as the tab has them). A new task goes first under today's heading (made when missing, as Today); a click ticks, a double click edits, Delete removes the task and the lines under it; an image pasted (⌘V) on the selected task or a file dropped on one goes to `notebook/assets/` (NB5) and under the task as `  ![](assets/…)`; inline Markdown shows as such. `KnowledgeTodo` changes task lines only (the rest of the tab byte for byte), saves with the hash check and makes an edit again on a tab changed meanwhile (3 tries; the task found by its line's text, nearest first; gone → nothing written). Edits wait in the commit queue (U2), flushed when the window hides and at launch. Opening writes nothing; the first task makes the tab (one commit). ⌃⌥T (Carbon, as Meetings Recorder) shows or hides it; so does the floating button (32 pt, the system's accent colour, every Space, never key, a little faint until hovered; a drag moves it, its place kept; right click: Show Todo, Quit AKit Todo); `akit-todo://` shows it, `/toggle`, `/add?text=…` adds a task without showing it (Raycast). The window: small, resizable, size and place kept; Esc or its close button hides it; the pin keeps it above other apps. The Notebook screen's **Todo Window** turns it on (started now and by a launch agent at login: M42) or off; AKit's launch starts it again when it was started before an update put a new copy in place. The base: the one the Knowledge screen opens with |
| NB12 | AKit Todo: tabs, notes, pastes | Asked by the user 2026-12-09 ("сделай вкладки", "текстареа а не инпут", paste of images and formats); the user chose each answer. **Tabs:** the notebook's own tabs (its files, its order), and Todo until its first task makes it; a click shows one and new tasks go into it, kept between launches; + is New Tab… (committed at once, as the Notebook's); a tab renamed or deleted meanwhile gives way to Todo; `akit-todo://add` goes to Todo unless `&tab=` names another. **The field:** several lines; the first is the task, the lines after it its note, written under the task indented by two spaces (blank lines inside kept: a list item goes on past a blank line while the next line is deeper); Return adds, ⇧Return starts a line, it grows to 8 lines. A double click edits the task with its note (its images stay). **Pastes and drops into the field:** an image (a screenshot, a copied picture, an image file) waits under the field and goes under the new task (`notebook/assets/`, NB5); a text file (json, js, md, txt …, UTF-8, ≤ 200 KB) puts its text in, Markdown and plain text as they are, other text as a fenced block of its extension; copied JSON longer than a short line goes in as a json block; other text is plain text; other files are refused. **The window:** a note's text with inline Markdown (its headings bold), its fenced code monospaced, the first 12 lines with Show All. |

## Screen

Work → **Notebook** (its own section; the Knowledge screen stays as it is):

```
┌ Notebook ─────────────── [Today] [New Tab…] [Base ▾] [Guide]
│ Inbox │ Plans │ Done today │ + │
├───────────────────────────────────────────────────────────
│  ## 2026-10-25
│  ☑ fix map rows in the list
│  ☐ add folder notes          (click ticks)
│  [image]                     (pasted screenshot)
│  see [[payments/orders-api]], https://…
└───────────────────────────────────────────────────────────
```

The base is the Knowledge screen's (the Base picker when there are several worlds).

- Links (2026-10-26, the user's request: open the notebook from Raycast): the app registers the
  `akit` URL scheme; `akit://<screen>` shows a sidebar screen, `akit://notebook/<tab>` a tab (any
  case; it waits until the tabs are read). The open window takes the link (`AppLink`, `RootView`).

## Steps

| # | Step | Done when |
|---|---|---|
| 0 | Spike: bundle Crepe offline; WKWebView round-trip of a test file (task lists, nested lists, tables, code, images, links, frontmatter, `[[links]]`); paste and drop an image; dark mode; bundle size | a table of what Crepe keeps byte for byte and what it rewrites, and go or no-go (fallback: Tiptap with its Markdown extension, or the note panel's text editor with a check-box preview) |
| 1 | Screen, tabs (NB2), editor, saving and commits (NB4), Changed on disk | write, tick and reorder in AKit, see the commit in the base's git, edit the same file in Obsidian |
| 2 | Images (NB5), links (NB6), Today (NB7) | paste a screenshot, click a link, start today's log |
| 3 | `akit notebook` (NB8), the skill, the sample base gets a notebook, guide `notebook.ru.md` | an agent adds a task when asked; the guide's screenshots come from the demo home |
| 4 | AKit Todo (NB11): `KnowledgeTodo`, the `AKitTodo` target, Todo Window, guide section | a task typed in AKit Todo is in `notebook/Todo.md` and the queue, an edit in the Notebook shows in its window (`AKit Todo --snapshot OUT [--open URL]` with a made-up HOME) |
| 5 | AKit Todo tabs, notes and pastes (NB12) | a task with a pasted JSON file and a screenshot is in another tab's file with its note, block and image (`--snapshot OUT [--paste FILE] [--paste-image PNG] [--paste-text T] [--submit]`, a pasteboard of its own) |

## Rules: AKit Todo (NB11, NB12)

```gherkin
Rule: R1 AKit Todo shows the Todo tab in a small window of its own, with AKit closed
  Scenario: Journey: capture a task with a screenshot
    Given AKit is closed and AKit Todo runs since login
    When I press ⌃⌥T in any app
    Then a small resizable window shows the Todo tab's tasks by day
    When I add a task with **bold** text, paste a screenshot on it and tick another
    And I press ⌃⌥T again
    Then the window hides and the app I came from has the keys
    And AKit → Notebook → "Todo" shows the same tasks and the image
    And the base's git has the commit

Rule: R2 The window and the Notebook edit the same file
  # task lines only; an edit from the Notebook, Obsidian or `akit notebook` shows in the window;
  # an edit made on a changed tab is made again; a task gone meanwhile → nothing written
Rule: R3 Tasks are grouped by day, newest first
  # a new task goes first under today's heading; opening writes nothing
Rule: R4 The window opens from a hotkey and from Raycast
  # ⌃⌥T and akit-todo:// toggle it; akit-todo://add?text=… adds a task, even when it launches AKit Todo
Rule: R5 A small floating button toggles the window
  # a drag moves it, its place is kept, every Space, never takes the keys

Rule: R6 The window shows the notebook's tabs
  # accepted by the user's choice 2026-12-09
  Scenario: Journey: a task with a note, a config file and a screenshot in the Work tab
    Given the notebook has the tabs Todo and Work
    When I show Work in AKit Todo and type "Check the deploy", ⇧Return and "it fails on start"
    And I paste config.json and a screenshot into the field and press Return
    Then notebook/Work.md has the task first under today's heading
    And under it the note, config.json's text in a json block and the screenshot
    And the window shows the note, the block and the image under the task
    And AKit Todo shows Work at its next launch
  # + adds a tab, committed at once; a tab gone meanwhile gives way to Todo;
  # akit-todo://add goes to Todo unless &tab= names another

Rule: R7 A task has a note, and the field takes images and text files
  # the first line is the task, the rest its note; Return adds, ⇧Return starts a line;
  # a text file goes in as its text (code fenced), copied JSON as a json block;
  # a file that is neither image nor text is refused; a double click edits the task and its note
```

## Open

- A tab per project after all (the user chose own tabs only for now).
- Broken `[[links]]` greyed; unused images listed by Lint.
- Images: a size cap, and whether a huge paste is scaled down.
- AKit Todo: ways to sort the same tasks (an Eisenhower matrix by `#urgent` / `#important`, then
  1-3-5 or Kanban as presets) — proposed, not decided; the tabs are the notebook's (NB12). Whether
  the Notebook's editor rewrites a task's `  ![](…)` line or its indented note and code on its next
  edit (Crepe round-trip, not checked yet). Rich text pasted as Markdown (bold, links from a page). The hotkey in Settings,
  a hotkey taken by another app reported, the floating button hidden.
