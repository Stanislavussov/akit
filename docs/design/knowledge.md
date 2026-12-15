# Knowledge base: maps of systems and notes an agent can search

Status: designed 2026-10-24 (grilling with the user); step 1 built 2026-10-24 (base, notes, links,
`akit kb`, the Knowledge screen, the commit queue, guide `knowledge.ru.md`; 1.3, K24: kinds in
`kb.yaml`, Properties and `akit kb set`, Kinds…, `area.yaml` and Area Settings…; 1.4, K25: the base
folder per world in `bases.json`, `akit kb path`, Settings → Knowledge; 1.5, K26: the sample base
`akit kb seed`, Add/Remove Sample Base…, `akit kb rm`); spike 2.0 (Excalidraw
bundle, results below) done 2026-10-24; 2.1 (reading `.excalidraw`, the map graph, `akit kb maps`,
`relations`, `new-map`, two seeded maps) built 2026-10-24; 2.2a (the read-only map view: Maps
in the list, view mode, a click on a block opens its note, map snapshots) built 2026-10-24; 2.2b (Edit,
saves of Excalidraw's own bytes, Changed on disk, maps in the commit queue, New Map…, Delete…) built 2026-10-24;
2.3 (map tabs, a dragged note becomes a linked block, Relations in the note panel, Rename… and
`akit kb rename`) built 2026-10-24: step 2 is done. 3.2a (the search index `.akit-index.sqlite` with FTS5,
`akit kb search`, `show`, `index`, the miss log; seed v3) built 2026-10-24. 3.2b (focus: `focus.json`, then
`area.yaml` `projects:`, then notes' `repo:`; `akit kb neighbors`, `context`, `focus`) built 2026-10-24. 3.3 (the
search field, the index line with Reindex, watching the base folder, a note Changed on disk, Focus… and Preview
Agent Context…) built 2026-10-24. 3.4 (the Pi template: `templates/kb-pi.md` in the core layer for Pi only,
`akit kb pi-template`, Knowledge → Pi Template…) built 2026-10-25: step 3 is done. 4.1 (lint: `KnowledgeLint`, `akit kb lint`, the Lint tab, Checks and grey links
in the note panel; seed v4 with the area `lint-examples`) built 2026-10-24: step 4 is done. 5.1 (proposals: `akit kb
propose`, `inbox`, `accept`, `reject`; `KnowledgeInbox`; seed v5 with two proposals) built 2026-10-25; 5.2 (the check model: `KnowledgeCheck`, `akit kb check`, `kb check-model`, Settings →
Knowledge check model, the origin `knowledgeBase`; seed v6 with a stored mark) built 2026-10-25; 5.3 (the Inbox
tab: Accept…, Reject…, Check Again, "Add an arrow?" on the map; `KnowledgeChecker` in AKitLab) built 2026-10-25; 5.4
(agent-drawn maps, K21: `akit kb propose --map`, the draft's preview and Accept… with Save Map in the Inbox, Draw Map
with Pi…, `KnowledgeMapDrawer` in AKitLab; seed v7 with a map proposal) built 2026-10-25: step 5 is done, see
[Proposals](#proposals). 6.1 (K18: the knowledge card of AKit Review, `context/knowledge-card.md`; profile
`knowledge_base:` / `knowledge_budget:`, Review Settings… → Knowledge base, `akit review --knowledge-base`,
`--knowledge-budget`) built 2026-10-25; 6.2 (the review passes' `akit_kb_search` / `akit_kb_show`, extension v13 after the merge with master's v12) built
2026-10-25: step 6 is done. K27 (folders and other repositories: `path:`, kind `folder`, `local` in `kb show` / `kb context`, Add Folder… and `akit kb add-folder`; seed v8) built 2026-10-25. K29 (the one-column note list with foldable spaces, Hide Note List) built 2026-10-31. K39 (`akit kb edit`, the whole note in a proposal, the diff of `kb propose`) built 2026-11-22. K40 (history: `akit kb history`, `restore`, History… and the dates under a note's and a map's buttons) built 2026-11-22. K34 (Ask Pi Log…: the call record, the stream as steps, Copy Full Log; Thinking per model) built 2026-10-31. K35 (Collapse All / Expand All, note tags) built 2026-11-02. K37 (groups in a space) built 2026-11-07. K31 (the order of the spaces: `.spaces.json`, drag and Move Up / Move Down) built 2026-10-31. K32 (Pi proposes changes from Ask Pi as Inbox proposals, cards in the chat; the note header's More menu) built 2026-10-31. K30 (Ask Pi about a note: `KnowledgeAsk` in AKitLab, `PiJSONStream` moved down from Review, the Ask Pi panel under the note with Ask Pi About This Note / This Section and the Edit selection, Open in Pi) built 2026-10-31. Step 7 waits for about two weeks of use on the work Mac (7.0: go or no-go from the miss log). Steps in [Steps](#steps). K41 (Find in Note ⌘F, Search Knowledge… ⇧⌘F from any screen, prefix words in the person's searches) built 2026-11-23. K42 (numbered notes first, by number, in the note list) built 2026-11-23. K43 (requirement notes: `kb scenarios`, test links from a scenario to its tests, `scenario-*` lint) built 2026-11-25. K44 (task notes and boards: `kind: task`, `akit kb board`, the Board view with drag, `task-*` lint and the Inbox's task check, a proposal keeps the moved status) built 2026-11-26. K45 (scenario coverage lint: an agreed scenario without a test, an outline's rows without tests, a step's terms no linked test mentions; repos without `origin` found by folder name; seed v15) built 2026-11-26. K46 (decisions of a feature: `decisions.md` in its folder, `akit kb decisions`, `akit kb decide`, the decisions button `/decide` and ⌥K in Pi and `/akit:decide` in Claude Code) built 2026-12-14. K47 (images of a note: `akit kb propose --note … --attach IMAGE`, `inbox/<id>.assets/`, Accept copies them into `assets/` beside the note in its commit, the read view and the Inbox show them) built 2026-12-15.
First use: the work Mac, with Pi.

## Goal

The agent knows the code of one repository, not the system around it: which service sends
which event to whom, which repository owns what, where the spec lies. The user wants to
describe the system once, by hand, and let the agent read it.

- The user draws maps of systems by hand (Excalidraw, inside AKit, offline).
- The text lives in Markdown notes; a block on a map links to its note.
- The agent searches the notes and walks the links of the maps through `akit kb …`.
- The agent may propose changes; the user approves each one.

## Decisions

| # | Question | Decision |
|---|---|---|
| K1 | Main reader | The agent. The maps are for the user, to describe and check the system. Both read the same files |
| K2 | Source of truth | A folder of files. SQLite is only an index: it can be deleted and rebuilt. No Postgres |
| K3 | Map editor | Excalidraw (MIT), bundled into the app, works without network. Maps are `.excalidraw` files in the base folder |
| K4 | How many bases | One base per "world" (work, personal). A subproject is an **area** (a folder) inside the base, not a base of its own, so a data pipeline across repositories stays one graph |
| K5 | Project focus | A project sets a **focus** (its area first), never a wall. The agent can follow a link into another area. Default focus: the area of the systems whose `repo:` matches the folder; the user can change it in AKit (stored in `~/.akit/local`, not in the repository) |
| K6 | Map ↔ note | A block's Excalidraw `link` is `[[note]]`; clicking it opens the note in a side panel (read, edit, copy, paste). Dragging a note onto the canvas makes a linked block. An arrow's label is the kind of relation; an arrow may link `[[flow-note]]` for long text |
| K7 | Several maps | Each map is its own space (a tab). One system may be on several maps (the same `[[note]]`); the graph joins the arrows of all maps. A block may link another map (`[[maps/payments]]`) to jump to it. Unrelated apps get their own maps with no shared blocks |
| K8 | Source of relations | Arrows bound to two blocks. Notes hold text and references; a note shows its relations, read from the maps, read-only |
| K9 | Space = area | A space of maps and an area of notes are one thing: `areas/<name>/` holds both |
| K10 | Obsidian | The base folder is a plain Obsidian vault (`[[links]]`, frontmatter). **Open in Obsidian** opens a note through `obsidian://open`. No plugin. Maps are edited in AKit only. AKit watches the folder and reindexes changed files |
| K11 | Git | The base is a local git repository **without a remote**. AKit commits each accepted change. On a work Mac the base never goes into the personal brain. Amended 2026-11-07 (K38): the base itself still has no remote, but on a personal Mac a text copy goes into the brain at each brain Sync Where the folder may be: K25 (it replaced the first rule "on a work Mac only under `~/.akit/local/`") |
| K12 | References | `repo:` is the git remote URL when the repository has one, else a `~/` path; AKit finds the local copy among its projects. `files:` are paths inside the repository. Files outside git use `~/` paths. Missing → grey link and a lint finding |
| K13 | Agent access | `akit kb context / search / show / neighbors --json`; the `/akit-context` skill teaches them (K28). No MCP server. A retrieval subagent on a small model is a harness matter: AKit may ship its template in a brain layer, the harness runs it |
| K14 | Agent writes | Only proposals: `akit kb propose` puts a change into `inbox/`. A light model checks it (duplicate, contradiction with a map, broken `[[link]]`) and only marks it; checks without a model (secrets, broken links) block at once. Accept / Reject is always the user's; Accept writes and commits. The agent never edits maps; it proposes an arrow in text ("Add an arrow?") |
| K15 | Checker model | A setting with a Picker (like Settings → Translation model). The user's choice for the work Mac: GPT-6 Luna, run through Pi |
| K16 | Context in a session | Only a template, once per Mac, for **Pi only** (no Claude Code): the core layer's AGENTS.md block in the file Pi reads in `~/.pi/agent`, through `akit apply --home`. 3–4 lines: there is a base, run `akit kb context` at the start of a task about systems, then `akit kb search`. Project files are never written; `akit kb context` works out the focus from the folder |
| K17 | RAG | Yes, in two steps. v1: SQLite FTS5 + the graph of the maps (a hit brings its neighbours). Embeddings later, only with a local model (no work text leaves the Mac), when keyword search misses. This lifts `review.md`'s "no embeddings" for the knowledge base only, at that step |
| K18 | AKit Review | Yes, the user wants it (2026-10-24), as step 6. Gather adds only a **card** of the systems an MR touches and their neighbours (names, one line each, relations), within the profile's `knowledge_budget` (8 000 tokens by default; the user found 1 500 too small); the roles get `akit_kb_search` / `akit_kb_show` for the rest. The profile field `knowledge:` keeps working |
| K19 | Token budget | The point of the RAG is to send little. `akit kb context`: a card, 4 000 tokens at most by default. `search`: the 10 best chunks (one chunk = one `##` section of a note), snippets first. `show`: a whole note only when the agent asks for it. Each command takes `--max-tokens`. The defaults are a first guess; tune them from real Review logs |
| K20 | RAG engine | All in one SQLite file: FTS5 with BM25 for words, `nodes` / `edges` tables for the graph, and (step 7) one vector BLOB per chunk with cosine similarity in Swift (Accelerate), no extension: macOS's system SQLite can't load `sqlite-vec` (checked 2026-10-24 on macOS 15.6.1: SQLite 3.43.2 is built with `OMIT_LOAD_EXTENSION`, the SDK header has no `sqlite3_load_extension`; `ENABLE_FTS5` is on and an FTS5 table with `bm25()` works). Embeddings from a local model (`NLContextualEmbedding` or Ollama) |
| K21 | Maps drawn by an agent | Added 2026-10-24 at the user's request. Pi draws a map from a prompt with [`@swiftlysingh/excalidraw-cli`](https://github.com/swiftlysingh/excalidraw-cli) (MIT; runs in the agent's harness, AKit ships no Node) and sends it with `akit kb propose --map AREA/NAME --file F`. The draft waits in Inbox; on Accept, AKit links each block whose label names one note to `[[note]]` and saves Excalidraw's own bytes. In AKit: **Draw Map with Pi…** (a prompt → Pi with no tools writes the DSL → AKit runs excalidraw-cli and proposes the draft; 2026-10-25 review: no shell for Pi). Spike answer 6 lists the format gaps |
| K22 | AKit and Pi | Added 2026-10-24 at the user's request: everything works from AKit (a button) and from Pi (an `akit kb` command with `--json` / `--yes`). The `/akit` skill (since K28 the setup skill) lists the person-only commands too, with the rule: run them only when the user asked for that action in the session; never accept or reject a proposal on your own |
| K23 | Separate folders | Added 2026-10-24 at the user's request: one area `areas/<name>/` per project, system or unrelated entity, with its own notes and maps; unrelated worlds get separate bases. Every create or proposal names its area; an agent proposes a new area instead of mixing unrelated systems, and the area is created on Accept |
| K24 | Kinds and settings | Added 2026-10-24 at the user's request: kinds and their fields are data in `<base>/kb.yaml` (defaults `service`, `flow`, `team`, `database`, `queue`, `external`; the user adds, renames, removes). A note's kind and fields change in the note panel's **Properties** or with `akit kb set NOTE KEY=VALUE`, one frontmatter line at a time. `areas/<name>/area.yaml` maps an area to projects (remotes, `~/` paths, globs), so focus and Review find the area for new clones and folders without setup |
| K25 | Base folder | Added 2026-10-24 at the user's request: the base folder is a setting per world (`~/.akit/local/knowledge/bases.json`, this Mac only), e.g. a folder in the user's Obsidian vault. Any local folder is allowed except inside the brain, a synced folder (iCloud Drive, CloudStorage, Dropbox, Google Drive) or a repo with a remote; this replaces the work-Mac rule "only under `~/.akit/local/`" (K11). **Open in Obsidian** opens the vault that holds the base |
| K26 | Sample base | Added 2026-10-24 at the user's request: `akit kb seed` / **Add Sample Base…** make a separate base `sample` with made-up content that shows every feature (each later step adds its feature to it); `kb seed --remove` / **Remove Sample Base…** move it to the Trash. `akit kb rm NOTE\|MAP\|AREA` removes from the terminal (to the Trash, one commit) |
| K27 | Folders and other repositories | Added 2026-10-25 at the user's request: the base is the one way in to the other repositories and local folders around a project (the backend of a frontend, a local wiki). A note's `path:` names its folder on this Mac (`~/…` or absolute); `kind: folder` (new default kind, fields `path`, `owner`) is a folder without git, and `service` gained `path`. `KnowledgeLocal` finds a note's folder: `path:`, else a `~/` `repo:`, else the clone of `repo:`'s remote among the projects lint knows; `akit kb show` gives it as `local` ("on this Mac"), `akit kb context` as `local` per system (`[~/…]`). **Add Folder…** and `akit kb add-folder FOLDER --area A [--name] [--description] [--yes]` (person only) write the note: kind service with the origin remote (password, token and query cut out; a remote that still looks secret is left out) for a git repository or a folder inside one, else kind folder; `path:`; the description given, else the README's first line (none with a secret); one commit, with the kind added to a `kb.yaml` that lacks it. Lint: `missing-home-path` for a `path:` that is no folder; a `repo:` whose clone is the `path:` folder is known wherever it lies; `files:` are checked from the top of the repository `path:` is in. Seed v8: orders-api has `path:`, lint-examples' home-path is a folder note |
| K28 | Two skills | Added 2026-10-25 at the user's request: the core layer's manual `/akit` was the only way an agent learned about the base, so Claude Code (no session block, K16) never found it unless the user typed `/akit`. Now the core layer also has `/akit-context`, **auto**: reading the base (`context`, `search`, `show`, `neighbors`, `relations`, `notes`, `areas`, `kinds`, `maps`, `lint`, `inbox`), `propose` and `check`, and `akit notebook` (≈ 12 KB instead of the whole 35 KB `/akit`). `/akit` keeps setup and the person-only `kb` commands, and points to `/akit-context`. The Pi template names `/akit-context`. New brains get both (`BrainSetup`); an existing brain gets the skill folder and its core line by a brain commit: since 2026-11-07 Skills → **AKit Skills…** or `akit skills builtin --yes` does it (and updates an older copy), then Update Home Folder |
| K29 | One-column note list | Added 2026-10-31 at the user's request (the note was narrow beside the app sidebar, Spaces and the note list): one list column instead of two. Each space is a foldable group with its note count, holding its maps, then its notes; a click on the space's row folds or unfolds it and makes it the chosen space (New Note… default, Area Settings…). The unfolded spaces are remembered per base on this Mac (UserDefaults, keyed by the base folder); opening a note or map unfolds its space. The space's context menu: New Note… (in that space), Area Settings…, Show in Finder, Delete…. **Hide Note List** / **Show Note List** (toolbar, ⌥⌘L; ⌃⌘S is the app sidebar's) hides the column so the note or map gets the whole width. Search hits still replace the list |
| K30 | Ask Pi about a note | Added 2026-10-31 at the user's request: questions about the note in view, in a chat at the bottom of the note panel, answered by the user's **own Pi with its own setup** (MCP servers such as Azure DevOps or GitLab, skills such as `/akit-context`, context files), so it can look things up. Each question is one `pi -p --mode json --offline` that forks the last good answer's session (failed or stopped answers are never forked), with `--exclude-tools edit,write` (reading and `bash` stay; `--tools` would drop extension tools) and `--append-system-prompt` (answer about this note, read the base and other systems, change nothing, the question's language, short); no `--no-*` flag. It runs in the space's project folder (the first `area.yaml` project that is a folder on this Mac, or a remote's local copy), else the base folder. The first prompt carries the base, the note's id, path, title and whole text (or only a quoted passage and the path); a follow-up only the question. Through `SendGate` with the origin `knowledgeBase` and the scrub, a confirmation before the first send to a destination, usage to the send log (purpose `knowledge-ask`). Chats live outside the base: `~/.akit/local/knowledge-ask/<base>/<chat>/` (`chat.json`, masked `chat.jsonl`, `sessions/`, masked `streams/`); the panel shows the note's latest chat, New Chat starts another. **Open in Pi** opens interactive `pi --fork <last good session>` in a terminal (`Launcher.openInteractive`). Core `KnowledgeAsk` in AKitLab (no model calls in AKitKnowledge). A passage: the read view's selectable text keeps the system's right-click menu and can't report its selection, so each `##` section is its own block with **Ask Pi About This Section** (a button at its top right on hover, and the menu of the space around the text); in Edit, **Ask Pi** asks about the selected text (`TextEditor` selection). Not on a map's note blocks (the canvas is Excalidraw's) |
| K31 | Order of the spaces | Added 2026-10-31 at the user's request: the spaces of the note list are reordered by dragging one onto another (it takes that one's place) or with **Move Up** / **Move Down** in the space's context menu. The order lives in the base, so it follows the base to another Mac: `<base>/.spaces.json` (`{"spaces": [names]}`), written and committed at once ("Reorder spaces", the base's one commit function under its git lock). Listed spaces come first in the file's order, the others after them by name; names that are no space are ignored and dropped at the next write; deleting a space removes it from the file in the same commit (spaces can't be renamed). `KnowledgeBase.areas()` returns this order, so `akit kb areas` and every other reader use it; no new command, so no skill change. The file is hidden: it is no space or note, lint and the index don't read it, Obsidian doesn't show it. Since agent-first.md step 2 (2026-12-13) the watcher follows it, so an order changed outside AKit (a pull, an agent, a hand edit) shows without ⌘R |
| K32 | Pi proposes changes from Ask Pi | Added 2026-10-31 at the user's request: in Ask Pi, Pi may change the base, but only as a proposal the user approves after seeing the diff: the existing `akit kb propose` flow (K14). The system prompt (replacing K30's "change nothing") says: never edit, write, move or delete files and don't commit; when the user asks to change, fix or add something in the base (or agrees that the note is wrong), run `akit kb propose --base <base> --author pi --note AREA/NAME --stdin --reason …` (for an existing note the changed `## Heading` sections, as the proposal format requires; for a new note its whole text; `--set` for a field) or `--arrow`. `--exclude-tools edit,write` stays. An answer's proposals are those new in `inbox/` since the question was sent **and** named in that answer's own json stream (the propose output prints the id), so another session's proposal never shows; their ids are stored in the entry (`proposals` in `chat.jsonl`). Each shows as a card under the answer: target, reason, checks, the diff Accept writes, and Accept… / Reject… / Show in Inbox, the Inbox's own actions and confirmations; after Accept the open note reloads. A card follows its proposal: pending while it is in `inbox/`, else Accepted (a commit "(accept proposal ID)" or "Close proposal ID") or Rejected or removed (`KnowledgeBase.state(ofProposal:)`). Also: the note header never cuts a label: `ViewThatFits` shows Copy, Paste, Open in Obsidian, Rename…, Delete… titled, else Copy and Paste as icons and the rest in a **More** menu, else all in the menu; Edit, Properties and Ask Pi stay titled |
| K33 | Ask Pi review fixes | 2026-10-31, after a review of K29–K32: Open in Pi's script prints the note id with `printf '%s\n'` and a quoted argument (no id in a comment), so a hostile file name runs nothing. On a work Mac, when Pi runs in a space's project folder (not the base folder), the destination must also pass `.code(.pi)` (the allowed list): the project's code could reach it; else nothing is sent and the message says to pick an allowed provider. Every Ask Pi that started Pi is in the send log (also stopped or timed out), with the system prompt counted. Pi's streams are masked as JSON (`JSONMask`, moved down from `ReviewMask`), and Review and Ask Pi share one Pi runner (`PiJSONStream.run`). The panel puts a refused question back only into the chat it was asked in, and a title change of the open note doesn't stop Pi. A space dragged down goes after the one it is dropped on (`move(space:onto:)`), `.spaces.json` is written inside the base's git lock, a space deleted while the order can't be written is still committed (the message says so), and fold state of spaces that are gone isn't saved. Round 2: proposal ids are reused once a proposal leaves `inbox/`, so an answer stores each proposal as `{id, created}` (old plain ids still read); a card binds only to the inbox file with that `created`, and counts it accepted only by the oldest accept commit at or after `created` and before the chat's next proposal with that id (`state(ofProposal:created:before:)`). An answer's proposals are only the `inbox/<id>.md` paths printed by its own `bash` calls that ran `kb propose` (matched by call id), and new since the question (a plain file listing, no checks). The base folder in the system prompt is shell-quoted. A space's deletion writes the order under the git lock. A question still stopping in a chat you left shows only there |
| K34 | Ask Pi log and thinking | Added 2026-10-31 at the user's request. **Log…** under each answer, and in the panel header for the whole chat, opens **Ask Pi Log**: how Pi was called and what it did. Each question writes `streams/qN.call.json` (masked): the arguments as run (the last one the prompt sent), working folder, model, thinking, fork and session files, start, end, exit status, error, usage, and when each tool call started and ended (noted as the stream's lines arrive). `KnowledgeAskLog` (AKitLab) reads the saved stream into steps: tool calls (start and end matched by `toolCallId`, else by tool name, else order) with arguments, result, error and time; the assistant's text and thinking; a model error. Copy Full Log (plain, masked, uncut), Show in Finder (the chat folder), Open Stream. Answers saved before show their stream without a call record. A **Thinking** picker beside Model passes `--thinking`; the level is remembered per model (`knowledgeAsk.thinkingByModel`), a model never used gets Lab's default Pi level (else `medium`). Each answer stores its model and thinking (shown under it). After review: what Pi read from a file that usually holds secrets (`SecretFilter.isSecretFile`: `.env`, `auth.json`, Pi's `mcp.json`…) is hidden as the session viewers do (`PiSecretFiles`), before the stream reaches the disk and again when it is read; `JSONMask` masks a value whose key names a secret (api key, token, secret, password, credential, authorization, cookie), in Review too. Tool times are kept by `toolCallId`; an end with no start is its own step; results are kept up to 200,000 characters in the sheet (Copy Full Log rereads them whole, off the main thread); a question never overwrites the files of one whose entry wasn't saved. After verification: every result shape of a secret call (a `toolResult` message with its `details.truncation` copy and `structuredContent` path, `turn_end.toolResults[]`, `agent_end.messages[]`, updates) keeps only role, call id, tool name, error flag, time and a hidden marker; a result without a call id follows the tool's last call without one; `SecretFilter` also counts globs that can name a secret file (`.e*`, `auth.*`, as the shell expands them) and an adapter's inner `args`/`arguments`. Pi's own session files in the chat's `sessions/` hold the raw tool output, like any Pi session in `~/.pi`; AKit shows only their path |
| K35 | Collapse All and note tags | Added 2026-11-02 at the user's request. Over the note list a **Spaces** strip with **Expand All** and **Collapse All** (⌥⌘←); the same two in a space's context menu. **Tags**: free-text badges on a note, kept as `tags: [a, b]` in its frontmatter (Obsidian's property; a string split at commas and spaces is read too; `#` dropped, spaces become `-`). A tag's color is a stable hash of its lowercased text (FNV-1a, 10 colors), so it is the same on every note and Mac. **Add Tag** under the note's title suggests the base's tags (most used first, then those containing the typed text); a tag another note has keeps its spelling. Tags show in the note list under each note and in `kb notes --json` (`tags`); Properties leaves `tags` to the badges | 2026-11-08: the list's rows overlapped when a note had many tags (wrapped tags made a row's height follow its width, and the list kept old heights); the row now shows its tags on one line, the rest as "+N", the full list in its tooltip. Same day: a space or group row could be lit as the selection (its row id is no note), and the selected note stayed selected inside a folded group, so AppKit drew it as a grey ghost over other rows; now only note and map rows select, and a note in a folded space or group is not given to the list as its selection (it stays open beside it).
| K36 | Add to Note | Added 2026-11-07 at the user's request: **Add to Note** under each Ask Pi answer sends Pi a fixed follow-up (`KnowledgeAsk.addToNoteQuestion`): work what answer qN said into the open note, in its sections, style and language, no copy of the answer and nothing the note already says, as `akit kb propose --note <id>`; the card with the diff shows under the new answer as in K32. The question names the answer by id and quotes its first 160 characters; Pi has the answer through the fork. The user's draft and passage stay. Pi keeps its whole setup (MCP, skills, extensions, context files); only `edit,write` stay excluded |
| K37 | Groups in a space | Added 2026-11-07 at the user's request (one flat list per space grew too long): a **group** is a folder of a space, `areas/<space>/<group>/`, except `maps/`. The note list shows a space's maps, then its groups, each foldable like a space with its note count, then the notes at the space's top. Folded groups are remembered per base on this Mac (UserDefaults, `area/group`); a group is unfolded until folded, and opening a note unfolds its group. **New Group…** in a space's menu makes the folder (nothing to commit, like New Area…); **New Note…** has a **Group** picker, and a group's menu has New Note…, Show in Finder and Delete… (the folder to the Trash, one commit). A note dropped on a group, or **Move to Group** in its menu, is a rename to `space/group/name` (links fixed, one commit); dropped on a space it goes to the space's top. One level: deeper folders stay inside their group. `akit kb new-note AREA NAME --group G` |
| K38 | Backup to the brain | Added 2026-11-07 at the user's request (a personal Mac, brain on a private GitHub repo): at each brain Sync (`akit sync`, Brain → Sync), before the pull and push, `BrainBackup` (AKitKnowledge) mirrors the text files of every base of this Mac (not the sample base, which has `.akit-seed.json`) into the brain's `knowledge/<world>/` and makes one brain commit "Back up knowledge and meetings" of just those paths (the brain's commit style); nothing changed, no commit. A one-way copy: the base stays where it is with its own git without a remote (K11), nothing is read back. Allow-list: `kb.yaml`, `.spaces.json`, `areas/**/*.md`, `*.excalidraw`, `*.yaml`, `notebook/*.md`, `notebook/.tabs.json`, `notebook/drawings/*.excalidraw`, `worklog/**/*.md`; never the index, locks, `.akit-pending.json`, the miss log, `inbox/`, `.obsidian/`, `.git/`, pictures or SVGs, hidden files, files over 5 MB or files that look like they hold a key or token (named in the result). Deleted notes leave the copy; a world whose base isn't on this Mac keeps its copy. Never on a work Mac or with a machine.json that can't be read ("Knowledge and meetings are not backed up on a work Mac."). A failure is one line in the Sync result; the pull and push still run. Off with Settings → Brain repo → Back up knowledge and meetings to the brain (`~/.akit/local/backup.json`, on by default). The meetings are copied the same way (meetings.md M36) |
| K39 | Edit an existing note from the terminal | Added 2026-11-22 at the user's request (an existing note couldn't be changed through the CLI except as `## Heading` blocks in a proposal). **`akit kb edit NOTE (--file F \| --stdin) [--set KEY=VALUE]… [--yes] [--json]`**, for a person only: no proposal; the text is what a note proposal takes, and the same checks (secret, target, links) and the same plan as Accept (`planEdit` in `KnowledgeEdit.swift`) give the diff, shown without `--yes`. `--yes` commits the pending edits (U2), backs the note up (`~/.akit/local/backups/knowledge/<world>/<time>/`), writes it and commits "Edit NOTE"; a note changed since the plan is refused, a failed commit puts it back; the same text says "Nothing changed". Refused for a note that doesn't exist (`kb new-note` or propose it). A note proposal (and `kb edit`) for an existing note now also takes **the whole note**: a text whose first non-blank line is its `# title`, or that starts with frontmatter, replaces the note; without its own frontmatter the note's stays. Loose text before the first `##` block without a title is still refused. `kb propose` prints the diff Accept would write (`diff` in `--json`) |
| K40 | History of every note and map | Added 2026-11-22 at the user's request (keep every version of each document and roll back). The base's git already keeps every version (each write commits: at once from the CLI, through the commit queue from the app and the watcher, the startup sweep for edits made while AKit was closed); K40 makes it visible. `KnowledgeHistory` (`KnowledgeHistory.swift`): `git log --follow -M --name-status` of the file, newest first (commit, date, message, path, change: added, changed, renamed with `from`, deleted), `pending` (the file differs from its last commit), `created`, `changed` (the file's date while pending). A removed note or map is found by its id or path. **`akit kb history NOTE\|MAP [REV] [--limit N] [--json]`** (read): the list, or with REV (a hash prefix of 4+ from the list) that version's text. **`akit kb restore NOTE\|MAP REV [--yes] [--json]`**, for a person only: the diff (a map's as its blocks and arrows), then with `--yes` the pending edits committed (U2), a backup, the version's bytes written (a removed file comes back) and a commit "Restore ID to SHORT (DATE)": a new version, so a restore is undone the same way. App: under the note's and the map's buttons a line with the path, **Changed**, **created**, the number of versions, "edits not committed yet" and a note's words (the last commit on hover); **History** (always titled) and **History…** in the list's context menu open the sheet: the versions, **Changes** (what Restore would change) or **Text**, and **Restore This Version…** with a confirmation. The demo home gets two made-up edits of orders-api (`tools/demo-home.sh`); shot `knowledge-history` |
| K41 | Find in a note, search from anywhere | Added 2026-11-23 at the user's request (find text quickly in the note in view, and search the base from any screen). **Find in Note** (⌘F, the magnifier left of Edit): a bar over the read view; `TextFind` (AKitFoundation) finds the text ignoring case and accents in what the note shows (the properties' values, then the text as `MarkdownText` draws it: no Markdown marks, no link targets); every match yellow, the current one orange and scrolled into view; Return / ⌘G next, ⇧Return / ⇧⌘G previous, round the end; Done or Esc. It works in the read view only: ⌘F in Edit leaves Edit (a SwiftUI `TextEditor` can't scroll to a selection). **Search Knowledge…** (⇧⌘F, Edit menu, and a magnifier in the toolbar of every screen but Knowledge): a sheet over any screen with the whole base's hits, ↑ ↓ and Return open the note at the section on the Knowledge screen; it reads the base if Knowledge was never opened. Both person searches (this sheet and the toolbar field) are prefix searches (`KnowledgeIndex.search(prefix: true)`: `"orde"*`), so hits follow the typing; `akit kb search` and the agents keep whole words. Hits mark the words in their snippets |
| K42 | Note order in the list | Added 2026-11-23 at the user's request (a run of task notes, `(1) SHOP-…` … `(7) SHOP-…`, showed in file-name order, not 1, 2, 3). In a group and at a space's top the note list shows the notes whose title starts with a number (`(1) …`, `2. …`, `3) …`, `[4] …`; not a date or `1.5`) first, by that number, then a thin line, then the other notes by title with digits read as numbers (`NoteEntry.inListOrder`). Only the list: `akit kb notes` stays in id order |
| K43 | Requirement notes: scenarios, test links, scenario lint | Added 2026-11-25 at the user's request (an audit of one feature's work: scenario IDs collided between parallel proposals, no test proved a scenario by any link, notes grew by appended "Update" sections). A requirement note keeps rules `R-<F>-NN`, scenarios `SC-<F>-NNN` and open questions `OPEN-<F>-NNN` in gherkin blocks, each headed by a `·`-separated comment line (sources with ADO IDs, `status:`, for scenarios `level:` and `journey`); the format is the `acceptance-scenarios` skill's. **Scenario IDs never go into a repository** (the user's rule, 2026-11-25: the scenarios are the user's own notes, the repositories the team's): a scenario links the tests that prove it by `# test: <repo> · <file> · <describe › title>` lines under its header, proposed like any change, so the person's Accept is also the check that the test proves the `Then`. `KnowledgeScenarios` reads the items (only inside gherkin blocks, so a `## R-…` heading is none; ADO IDs are the numbers after `ADO`, not `rev. 3` or a Figma node); **`akit kb scenarios [NOTE] [--work-item ID] [--status S] [--json]`** lists them with their links. Lint gets five rules: `scenario-duplicate-id` (error), `scenario-header` (no or unknown status or level, no `Rule:`/`Scenario:`/`Question:` line, a malformed link, a scenario before any rule), `scenario-feature-code` (two codes in one note), `scenario-unknown-id` (a cited ID of a known code that no note defines), `scenario-test-missing` (a link whose file or test name no local copy of the repository has, its worktrees read from `.git/worktrees/*/gitdir` without git). The flow runner reads the same command for its scenario gates (`flows.md` F26). With it: the temporary file of an atomic save (`note.md.sb-1a2b3c4d-Xy7Zq9`) is ignored by the watcher and refused by the commit queue, so commit messages no longer name notes that don't exist. |
| K44 | Task notes and boards | Added 2026-11-26 at the user's request (a feature's delivery order was drawn as an Excalidraw picture whose state had to be redrawn by hand; the user wanted to drag a task's state, like Backlog.md, but inside AKit and on the notes the base already has). A **task note** is a note with `kind: task` (a default kind, fields `ado, status, depends, rule`): `ado:` the work item ID (digits, required), `status:` `todo`, `doing`, `review` or `done` (required), `depends:` the ADO IDs it waits for, `rule:` the `R-…` IDs it delivers; its title's number (K42) is the order of delivery. The **board** of an area or a folder (`KnowledgeBase.board(folder:)`, **`akit kb board FOLDER [--json]`**, the **Board** row of a group or a space's top that has task notes) has no file of its own: it reads the task notes into the columns To Do, Doing, Review, Done (and Check Fields for a missing or unknown status), each by title number; a dependency names the task note of its ADO ID anywhere in the base, and a card whose dependency with a note isn't done "waits". A click on a card opens its note beside the board; a double-click (or Open in New Window, also on a note in the list) opens it in its own window (`NoteWindow`, a `WindowGroup` per note, not restored at launch): read from disk again whenever the screen reloads or saves, a status picker for a task note, links open further note windows, editing stays in the main window (Show in AKit). Dragging a card sets the note's `status:` line (`move(task:to:)` → `setProperties`, P4), saved at once and committed through the queue (U2); `akit kb set NOTE status=…` and Properties do the same, and the watcher reloads the board on an outside edit, so the status lives in one place. **Validation on the way in:** lint `task-field` (warning: a required field missing, a status not in the list, an ID that isn't digits) and `task-duplicate-ado` (warning: two task notes of one work item); the Inbox's **task** check runs on the note a proposal would make and fails (red, blocks `propose` and Accept) when the board can't read it, warns (orange) without `description:`; Properties always lists the task fields and marks a wrong one red. A proposal that rewrites a task note keeps the `status:` on disk unless it sets `status` itself (`--set status=…`, seen in the diff): the status is the person's. The notation (where task notes live, their names and titles, links, order, fields) is in the `/akit-context` skill. Statuses are fixed in code for now; a base that needs other columns is an open question |
| K45 | Scenario coverage lint: what a script can see of a test proving a scenario | Added 2026-11-26 at the user's request (a model's read of one feature's 30 scenarios against their linked tests found 11 that the tests prove only in part and 3 agreed ones without a test; K43's lint passed them all, because it checks only that a linked title is in the file). Three rules without a model: `scenario-untested` (warning: an agreed scenario without a `# test:` link), `scenario-examples-untested` (warning: an outline with more `Examples:` rows than linked tests, none parametrized: a call after `.each(…)` or a table, or a title with `%s` / `$name`) and `scenario-step-untested` (hint: a term of the steps or rows that no linked test's call mentions: quoted text, a dotted name like `customer.firstName`, an HTTP status, a constant with a digit, `_` or `-`). `KnowledgeTestSource` finds a test by its title as a string literal and reads its call from `(` to the matching `)`, past strings and comments; no parser of the test's language, and helpers and `beforeEach` aren't read, so the step rule is a hint. The last two rules run only when every link's test is on this Mac. `KnowledgeScenarios` keeps a scenario's `steps` and `examples` (in `kb scenarios --json` too). The repos in the projects folder without an `origin` remote (`Projects.localOnly`) are found by folder name, so a link to a never-pushed repo is checked at all (it was skipped silently). Whether a test proves a step's meaning ("the same screen as…", "is required") stays the person's check at Accept. |
| K46 | Decisions of a feature, saved from a session for the next ones | Added 2026-12-14 at the user's request (decisions made in a session were lost to the next one, in Pi and in Claude Code alike; the user wanted one button in both that keeps them in AKit). Chosen by the user: the decisions go into the folder of the feature the session's task belongs to (`spikes/<feature>/`), the user's and the agent's both, saved at once without a confirmation, and a new session reads them on demand (the `/akit-context` skill), not injected at every start. A feature's decisions are one note, `decisions.md` in its folder, titled `# Decisions`, one `## Topic` section per decision (the decision, why, "Decided by: user" or "agent"); a changed decision replaces its section, so the note holds what is decided now and the base's git keeps the rest. `akit kb decisions (FOLDER | --ado ID)` reads it; `--ado` finds the folder of the work item's task note (`ado:`), else of a note named "ID …", and refuses notes in several folders. `akit kb decide (FOLDER | --ado ID) (--file F | --stdin) [--drop TOPIC]…` is the one write an agent does without a proposal, and only when the user asked: the text is `## Topic` blocks only (no title, frontmatter or loose lines), the checks of a proposal (secret, links), an existing note backed up, one commit "Save decisions in FOLDER"; the folder must exist (a new feature folder starts with a proposed note). The button is one prompt (`CapturePlugin.decidePrompt`) sent as the user's message: the akit Claude plugin's command `/akit:decide` (plugin 1.2.0) and, in the Pi extension `akit-record.ts`, `/decide` and ⌥K (⌥D is Pi's delete-word), queued as a follow-up while a run goes; `akit insights install` installs both. The agent finds the folder from the branch's work item ID, asks when there is none, writes in the language of the folder's notes, and says what it saved |
| K47 | Images of a note | Added 2026-12-15 at the user's request (an agent transcribed a design document of 13 pictures into a note; inlining them as base64 made a 2.4 MB proposal that the 256 KB limit refused, and the user chose image files in AKit over a larger limit). A note's images are **files in `assets/` beside the note** (`areas/<area>/<folder>/assets/<name>`), linked from its text as `![caption](assets/<name>)`, the notebook's way (NB5) and Obsidian's. An agent brings them with the note proposal: **`akit kb propose --note AREA/NAME (--file F | --stdin) --attach IMAGE…`** (`--json` adds `images`). They wait in **`inbox/<id>.assets/`** beside the proposal, untracked and never indexed; the proposal's text stays under 256 KB, the images don't count. The Inbox's **images** check fails (blocks `propose` and Accept) for a name that isn't letters, digits, `. _ -` with an image extension (png, jpg, jpeg, gif, webp, heic, svg, pdf), an empty image or one over 20 MB, more than 100 MB together, a name brought twice, an attached image no `![…](assets/NAME)` link of the text shows, a link to an image neither attached nor in the note's `assets/`, and a name the note's `assets/` holds with other bytes (the same bytes are linked, not written twice); an SVG's text goes through the secret check. **Accept** (`kb accept ID --yes`, Accept… in the app) copies the new images into the note's `assets/` and commits them with the note in one commit, then removes `inbox/<id>.assets/`; an image changed since the plan, or a place taken since, refuses it, and a failed commit puts everything back. **Reject** takes the images to the Trash with the proposal. The read view (and a note's own window) draws a line that is only `![caption](link)` as the picture at most its own size with the caption under it (a double-click opens it), for links inside `areas/` only: no web or `data:` image, no `..`, no symbolic link out of `areas/`; one that names no image says so. The Inbox shows the proposal's images as thumbnails. `assets/` is never a group of an area, and no note goes into one. Search, `kb show`, the agent card and the brain backup (K38: no pictures) read only the text. Open: lint of image links that broke when a note moved, Export PDF draws the caption only, `kb edit` has no `--attach` |

## Layout

```
~/.akit/local/knowledge/work/          (the default folder of the world work; one folder = one base, git without remote)
├── areas/
│   ├── payments/
│   │   ├── orders-api.md               note of a system
│   │   ├── billing.md
│   │   ├── flows/order-to-billing.md   note of an arrow
│   │   └── maps/overview.excalidraw    a tab of the "payments" space
│   └── logistics/ …
├── inbox/                               agent proposals waiting for Accept / Reject (untracked;
│   └── .gitkeep                         only this file is committed, so inbox/ is tracked, P3)
├── .spaces.json                         the order of the spaces (K31), committed
└── .akit-index.sqlite                   index, rebuildable, git-ignored
```

The folder is the default; `~/.akit/local/knowledge/bases.json` may set another one per world
(K25), like `~/Notes/Vault/kb` inside an Obsidian vault or the vault itself. The vault's own notes
outside `areas/` stay untracked, and `.obsidian/` is git-ignored. A vault with Obsidian Sync on
(`.obsidian/sync.json`, or the core plugin `sync` enabled in `core-plugins.json` or
`core-plugins-migration.json`) uploads the base with it: on a work Mac the folder is refused, on
another Mac it is allowed with a warning that `kb path`, `kb init` and Settings → Knowledge show
(review 2026-10-25).

When the app opens a base it sweeps it once: `git status --porcelain -z -- areas/ kb.yaml` (with
`GIT_OPTIONAL_LOCKS=0`) names what differs from the last commit, and those paths join the commit
queue (`KnowledgeCommitQueue.sweep`), so an edit whose enqueue was lost (the lock was held at quit,
a crash) still gets its commit; `inbox/` never. Git in a base runs only where the base has its own
`.git` (only `init` runs without one), with `GIT_CEILING_DIRECTORIES` at the base's parent, so a
base that lost its `.git` never commits into a repo above it.

A note of a system:

```markdown
---
kind: service
repo: git@gitlab.example.com:shop/orders-api.git
files: [src/events/order-created.ts]
---
# Orders API
Free text…
```

## Proposals

Built in 5.1 (K14, K23, K24, P3). An agent changes the base only by a proposal: `akit kb propose`
writes one file `inbox/<yyyy-MM-dd>-<slug>.md` (UTC day; `-2`, `-3` … when taken) and nothing
else. It is never committed, queued or indexed; `git status` shows it as `?? inbox/<id>.md`.

The file (`KnowledgeProposal.text`, read back by `parse`):

```markdown
---
id: "2026-10-25-payments-billing"
kind: note                        # note | arrow | map (5.4)
target: "payments/billing"        # note: the note id; arrow: the map id, or none; map: the map id
reason: "Retries were missing"    # --reason, optional
created: "2026-10-25T09:12:00Z"
author: "pi"                      # --author, else "claude" under Claude Code, else none
set:                              # --set KEY=VALUE, note only (K24)
  "owner": "team-a"
arrow:                            # arrow only: note ids, the label, the map
  from: "payments/orders-api"
  kind: "events"
  to: "payments/billing"
  map: "payments/maps/overview"
---
## Retries
Three tries with backoff.
```

| Kind | Body | Accept (person only) |
|---|---|---|
| note, target exists | `## Heading` blocks only (no frontmatter, no `# title`, no loose text before the first block) | each block replaces the section with that heading (the blank line after the heading kept) or is appended; then each `set` key through `KnowledgeNote.setting` |
| note, target exists, whole text (K39) | the whole note: frontmatter first, or a `# title` as its first non-blank line | the text replaces the note; without its own frontmatter the note's frontmatter stays; then `set` |
| note, new target `AREA/NAME` | the whole note; `# NAME` is added when it has no title and no frontmatter | the file is created; a new area's folder too (K23, no `area.yaml`); then `set` |
| arrow | empty | writes nothing: "Add the arrow A -kind-> B on map M in the app (Knowledge → Inbox)", exit 2, the proposal stays |
| map (5.4), target `AREA/maps/NAME` | the draft's blocks and arrows as text (`Blocks: …`, `Arrows: …`); the draft itself beside it, `inbox/<id>.excalidraw` | in the app only (below); `kb accept` writes nothing: "Open Knowledge → Inbox to accept a map.", exit 2 |

Checks without a model block `propose` at once, and are run again by `kb inbox` and before
Accept (the base may have changed): `secret` (body, reason, `set`, arrow: `SecretFilter.masked`
changes the text, or `PRIVATE KEY`), `target` (no `..`, no absolute or `~` path, no hidden part,
not `inbox/`, not a `maps/` folder, a new note names its area, the file stays inside `areas/`),
`links` (every `[[link]]` / `akit:` link of the body resolves, the proposed note itself counts;
ambiguous is a warning), `arrow` (both ends are notes, the map exists). The model's marks (5.2)
come on top and never block.

The Inbox tab (5.3) lists `proposals()` with these checks and the stored marks, and shows the
selected one's `planAccept` diff. **Accept…** of a note asks with the diff, then runs `accept`
(the window's pending saves are queued first). **Reject…** runs `reject`. **Check Again** runs
`KnowledgeChecker.run` (AKitLab), the same call as `kb check`; a refused gate shows its "Not sent: …"
reason. **Accept…** of an arrow opens its map in Edit (the named map, else the one map of its ends'
areas, else a question which: `arrowMaps`) with "Add an arrow?" (`planArrow`: each end's first block,
or a new block with the shortest link that resolves to the note from the map and the note's title).
**Add** draws it in the canvas (bridge.js `akitAddArrow`: new blocks right of the drawing, an arrow
bound to both blocks with its label), force-posts the change through the normal checked save (the
map's commit waits in the queue, U2), then `closeArrow` removes the proposal and its marks, only once
the map on disk has the arrow; nothing is committed for the untracked proposal. The badge
**Inbox (N)** and the list follow every `inbox/` change the watcher sees.

The check model (5.2, K15): `akit kb check ID [--model provider/model] [--json]` (agents may run
it) sends one call through `ModelCall` with the origin `SendOrigin.knowledgeBase` (any Pi
destination is allowed, like `mergeRequest`; anything else needs the allowed list) and the purpose
`kb-check`, so the sending policy, the scrub, the monthly limit and the send log apply. The model
is `LabSettings.knowledgeCheckAgent` (Settings → Knowledge check model, a `PiModelPicker`, or
`akit kb check-model MODEL [THINKING] [--harness]`). Models come only from the harness's own list
(`LabRuns.models`: `pi --list-models`, Claude Code's aliases), never typed in (2026-10-25, user's
rule): unset, the model is picked at call time from that list (Pi: the first of
`KnowledgeCheckModel.lunaModels` it lists, `opencode-go/gpt-6-luna` at home or
`github-copilot/gpt-6-luna` on the work Mac, else its first; Claude Code: haiku), at thinking `low`;
a model the harness no longer lists is refused with the list. The harness is a choice too: Pi
(default) or Claude Code, only the installed ones, each remembering its last model
(`LabSettings.knowledgeCheckModels`; a non-Pi harness needs the Sending policy's list, as the origin
allows only Pi). Draw Map always runs Pi, so it takes Pi's check model. `KnowledgeCheck` (core, no call, C1) builds the input: the proposal, then
candidates of at most 1500 tokens: the best 5 sections of searches for the proposal's words
(its target's name, headings and text; each cut to 800 characters) and the arrows touching its
notes (1 hop), cut from the end. The answer `{"marks": [{kind, note, edge, link, message}]}` with
kind `duplicate`, `contradiction` or `broken-link`: fields beyond the schema and marks of other
kinds are dropped, messages are masked and cut to 300 characters; anything else in the answer
(an "accept") is ignored. The marks are kept in `inbox/.<id>.check.json` (hidden: not a proposal,
not counted; untracked; `WatchFilter` treats it as `inbox/`) with the proposal file's SHA-256, so
`kb inbox` shows them (`modelCheck`, `stale` after the proposal changed). Accept and Reject remove
the file.

Map proposals (5.4, K21, `KnowledgeMapProposal.swift`): an agent draws a map with
[`@swiftlysingh/excalidraw-cli`](https://github.com/swiftlysingh/excalidraw-cli) in its own harness
(AKit ships no Node) and sends it with `akit kb propose --map AREA/NAME (--file F.excalidraw |
--stdin) [--reason T]`. `propose` copies the draft to `inbox/<id>.excalidraw` (written before the
proposal file, so a map proposal never lacks it; at most 2 MB) and writes the proposal (id from the
map id, `2026-10-25-payments-maps-flow`); `--json` adds `draft`. Refused: a file `ExcalidrawFile`
can't read or without elements, a secret in any element's text or link, a name other than
`AREA/NAME` or `AREA/maps/NAME` (no `..`, no absolute path, nothing hidden, not `inbox/`). An existing
map is "replaced" (the `target` check says so); a new area is created on Accept (K23). The checks
are `secret`, `target` and `map` (the draft is there and parses). The draft is never counted apart
(`WatchFilter.inboxCount`) and goes to the Trash with its proposal on Reject.

`planMap` reads the draft as `MapGraph.labels(in:)` does (bound text first, else the free text whose
centre lies inside the smallest shape: excalidraw-cli's labels are free text) and matches each
shape's label to one note (`KnowledgeInbox.match`): the link rules (P1, the label read as `[[label]]`
from the map's path, so the map's own area wins), else a note's title, ignoring case. One note: the
shape gets the shortest `[[…]]` that resolves to it from the map; ambiguous or none: it stays plain
and is listed. The plan's diff lists blocks and arrows by label (`+ block billing`, `- arrow …`,
kept ones indented) against the map it replaces. The Inbox shows the draft on a read-only canvas
(the key `inbox/<id>.excalidraw`, never saved as a map), the links and the plain labels. **Accept…**
puts that canvas in Edit and sets the links through the bridge (`akitSetLinks({elementId: link})`,
on the shape that holds the label); **Save Map** takes `akitSerialize` (Excalidraw's own bytes, so
`source` becomes `akit-web://app`) and `acceptMap` saves it: the queue is flushed (U2), the map must
still be as planned (absent, or hashing to the planned bytes, as `saveChecked` checks), the proposal
and the draft unchanged; a replaced map is backed up like a note; then the map is written (a new
area's folder too), the proposal, draft and marks removed, and one commit holds only the map
(`Add map M (accept proposal ID)` or `Replace map M …`); a failed commit puts everything back.
**Cancel** reloads the draft without links. The new map opens in the Notes tab.

**Draw Map with Pi…** (the Knowledge toolbar; R-AP): an area (or New Area…), a map name, what the
map shows and a Pi model (`PiModelPicker`; empty = Settings → Knowledge check model). Run makes one
`ModelCall` (`KnowledgeMapDrawer`, AKitLab): `pi -p --mode json --no-session --offline --no-tools
--no-skills --no-context-files --no-prompt-templates`, so Pi has no shell and runs nothing. The
input is the person's words, the area and map names and the area's note names (all scrubbed); the
system prompt asks for excalidraw-cli's DSL (`[orders-api] -> "events" -> [billing]`, note names as
block labels) and a one-line reason as `{"dsl", "reason"}` (a fenced block is read too). The gate
checks the origin `.knowledgeBase` (it carries the note names), and the monthly limit and the send
log apply (purpose `kb-draw`): the log records exactly what was sent. AKit then draws the DSL itself
without a shell, through `ChildProcess` (Stop cancels it): `excalidraw-cli create --inline <DSL> -o
<tmp>/NAME.excalidraw` when `excalidraw-cli` is on the PATH, else `npx --yes
@swiftlysingh/excalidraw-cli create …` (AKit ships no Node; without either the sheet says so and
Run stays off). A DSL that is empty, longer than 20 000 characters or starts with `-` (it is one
argument) is refused. The draft goes to `propose(.map …)` in-process (author `pi`, the reason from
Pi); no `akit` subprocess. The sheet shows each step; on success the Inbox opens on the new
proposal. Pi without AKit, in the terminal, still draws as before: the `/akit-context` skill's recipe runs
excalidraw-cli and `akit kb propose --map` in Pi's own shell.

Accept (`kb accept ID [--yes]`, `planAccept` + `accept`): without `--yes` it prints the diff and
exits 0. With it: the commit queue is flushed (U2), the note is backed up to
`~/.akit/local/backups/knowledge/<world>/<yyyy-MM-dd'T'HHmmss.SSS>/areas/…` (0600), written,
the proposal file is deleted, and one commit holds the note (`Edit NOTE (accept proposal ID)` or
`Add note NOTE (…)`; plus `inbox/.gitkeep` for a base made before 5.1). A note changed since the
plan is refused; a failed commit puts the note and the proposal back. Reject (`kb reject ID
[--yes]`) moves the file to the Trash; there is nothing to commit.

## Screen

Knowledge (sidebar): one list column on the left (since K29: foldable spaces, each with its maps
and notes; **Hide Note List** hides it), then a map (Excalidraw, in tabs) or the note panel with
**Open in Obsidian** and, since K30, **Ask Pi** (a chat panel under the note); **Inbox** and **Lint** as tabs of the screen.

## Steps

| Step | What | Built |
|---|---|---|
| 1 | Base folder + git without remote; Knowledge screen: spaces, note list, note panel (read and edit), **Open in Obsidian** | 2026-10-24: `AKitKnowledge` (base, notes, links, `KnowledgeGit`, `KnowledgeCommitQueue`), `akit kb areas/notes/init/new-note`, the Knowledge screen with New Area…, New Note…, Delete…, Edit, Copy, Paste; batch commits on tab close, after 5 min, at quit and rebuild |
| 2 | Excalidraw in the app, offline: map tabs, block ↔ `[[note]]`, jump to another map, relations from arrows | 2026-10-24: the bundle and `MapCanvasView` (2.0), `ExcalidrawFile`, `MapGraph`, `akit kb maps/relations/new-map` (2.1), the map view (2.2a), Edit with checked saves and Changed on disk (2.2b), map tabs, drag a note onto a map, Relations, `KnowledgeRename` and `akit kb rename` (2.3) |
| 3 | SQLite index (FTS + graph); `akit kb search / show / neighbors / context --json`; the Pi template in the core layer; the `/akit` skill | 2026-10-24/25, done (3.2a, 3.2b, 3.3, 3.4): (3.2a) `KnowledgeIndex` (`<base>/.akit-index.sqlite`: files, notes, nodes, edges, chunks + FTS5; schema version with "Update akit"; incremental refresh under `.akit-index.lock`, `stale` when busy), `Budget` (tokens ≈ bytes / 4), `.akit-misses.log`, `akit kb search / show / index`; (3.2b) focus of a folder (`focus.json` override, then the first area whose `area.yaml` `projects:` names its remote, `~/` path or glob, then the area of a note whose `repo:` is its remote or `~/` path; remotes through `ProjectRecords.normalizedRemote`), `akit kb neighbors NOTE [--depth 1; (3.4, K16) the Pi template: `templates/kb-pi.md` in the core layer, listed as `{template: kb-pi.md, to: AGENTS.md, when: target == pi}` through `LayerEditor.addingFile` (read-back verify, one brain commit), so `akit apply --home` writes it only into Pi's AGENTS.md, never `~/.claude/CLAUDE.md`; `akit kb pi-template [--yes] [--json]` (person only; commits the base's pending edits first; a second run says "already set") and Knowledge → Pi Template… with its own preview, then Update Home Folder… |2]`, `akit kb context [FOLDER]` (the focus area's notes with title and one line, the arrows touching them, their neighbours in other areas; ≤ 4000 tokens, `truncated`), `akit kb focus [FOLDER] [--set AREA \| --clear]` (person only); (3.3) the search field in Knowledge (hits by section, a click opens the note at that section), the index line (notes, sections, stale) with Reindex, `KnowledgeWatcher` + `WatchFilter` (outside edits reindexed within about a second and joined to the batch commit; inbox/ only counted; an open note or map changed outside asks Reload / Keep Mine), Focus… and Preview Agent Context… (exactly `akit kb context`, with its tokens) |
| 4 | Lint: block without a note, unbound arrow, broken repo/file references | 2026-10-24 (4.1): `KnowledgeLint` with errors (broken link, map that doesn't parse), warnings (ambiguous link, block without a note, unbound arrow, `repo:` not a known project, `files:` path missing in the local copy, `~/` path missing) and hints (kind not in `kb.yaml`, K24; a block of an unrelated area, R-SEP: no map of one area jumps to one of the other). Known projects: `origin` remotes of the repos in the projects root (and one folder below), the project stores' ids, the areas' `area.yaml` remotes, all through `normalizedRemote`. `akit kb lint [--json]` (`{base, findings, counts}`), the Lint tab (Open, Create Note…, Check Again), Checks and grey links in the note panel; the seed's area `lint-examples` has one finding per rule |
| 5 | `akit kb propose`, Inbox, the light-model check, Accept / Reject with a commit | 2026-10-25 (5.1): `KnowledgeInbox` (`KnowledgeProposal` file format, checks without a model, `planAccept`/`accept` with a backup and one commit, `reject` to the Trash), `inbox/.gitkeep` in new bases, `akit kb propose / inbox / accept / reject`, seed v5 with a note and an arrow proposal; see [Proposals](#proposals). 5.2: the check model (`KnowledgeCheck`, `kb check`, `kb check-model`, Settings → Knowledge check model, `SendOrigin.knowledgeBase`, purpose `kb-check`, marks in `inbox/.<id>.check.json`, seed v6). 5.3: the Inbox tab (the list with checks and marks, the diff, Accept…, Reject…, Check Again through `KnowledgeChecker`, an arrow drawn on its map with "Add an arrow?" and closed by `closeArrow`, the badge Inbox (N)). 5.4: agent-drawn maps (`kb propose --map`, the draft beside its proposal, `planMap` / `acceptMap`, the draft's preview, Accept… with links set on the canvas and Save Map, Draw Map with Pi… through `KnowledgeMapDrawer`, purpose `kb-draw`, seed v7): step 5 is done |
| 6 | AKit Review reads the base (K18) | 2026-10-25 (6.1): `AKitReview → AKitKnowledge`; Gather refreshes the base's index, maps the change to systems (the repository's remote through `normalizedRemote` → areas by `area.yaml` `projects:` and notes' `repo:`; notes whose `files:` names a changed path, as a file or a folder, come first), and writes `context/knowledge-card.md` (`ReviewKnowledgeCard`): an untrusted-text header, systems with one line each, relations `A -kind-> B`, neighbours one arrow away; scrubbed with the pack, within `knowledge_budget` (default 8000 tokens; cut from the end, marked, a context gap). A `knowledge:` folder that is a base gives only its card (no notes, no `inbox/`). Profile `knowledge_base:` (a world or a path, `KnowledgeBase.choose`) and `knowledge_budget:`; Review Settings… → Knowledge base (Picker of this Mac's bases, None) and Knowledge budget, Save Knowledge… with a diff; `akit review … --knowledge-base WORLD\|PATH --knowledge-budget N`. 6.2: the review extension v13 (v8 on the branch) registers `akit_kb_search` (query, area, limit ≤ 10) and `akit_kb_show` (note, section) in the review passes only when AKit sets `AKIT_REVIEW_AKIT` (an absolute, executable akit: this process, else the one on the search paths) and `AKIT_REVIEW_KB_BASE` (the base Gather used, `knowledgeBasePath` in `run.json`); each call is `execFile` of `akit kb search\|show … --json --scrub --max-tokens 4000 --base B` (no shell, 20 s, 64 KB), saved in `mcp/calls/` with the server `akit-kb` (the run log). `--scrub` masks the answer with the pack's scrubber and the Lab patterns. Without the two variables the tools Pi declares are exactly v12's (a test hashes them). Step 6 done 6.3 (2026-10-25, the user's request "read just the description, go to the content only when needed"): every note needs `description:` (lint `missing-description`, warning; seed v10 gives every note one, `lint-examples/no-description` shows the rule); the review rules say read the card's lines and search snippets first, `akit_kb_show` only when a note's line says it holds what is needed, one `section` when possible, and report a missing fact as a gap with `system: knowledge`. `ReviewKnowledgeGaps` lists per run the searches no search with the same words answered, those reported gaps, and the notes the review used (card, hits, opened) without a description; the run shows "Missing in the knowledge base" with Propose Note… / Propose Description… (a proposal with `description` set, author `akit-review`, the run in its reason) into the base's Inbox; `akit review kb-gaps RUN [--json]` |
| 7 | Embeddings with a local model, if FTS misses (K17) | — |

## Open

- Ask Pi's read view (K30) draws each `##` section as its own block, so a reference-style link
  (`[text][ref]`) or a footnote whose definition is in another section shows as plain text there.
  Rare in the bases so far; pass the definitions to every block if it shows up.
- An Ask Pi proposal card (K32/K33) can show the wrong outcome when the same id is used twice
  on one day for the same note outside its chat: chat A's proposal is rejected (an untracked
  file leaves no commit), another chat or agent then proposes the same note and it is accepted;
  A's card says Accepted. The fix, if it shows up: write the proposal's `created` into the
  accept and close commit messages and match it in `state(ofProposal:)`.

- Where `akit kb context` looks for the base when a Mac has more than one. (K16's words were
  chosen in 3.4, 2026-10-25: "## Knowledge base" and two lines, in `KnowledgePiTemplate.text`;
  the user can change them in the brain, `layers/core/templates/kb-pi.md`, though a later
  `akit kb pi-template` writes AKit's text back.)
- How AKit reads and writes the file it edits (steps 2.1 and 2.2b). The bundle is settled: see
  [Spike 2.0 results](#spike-20-results).

## Spike 2.0 results

Run 2026-10-24 in the app's own web view (`MapCanvasView`, debug snapshot
`--section knowledge --tab map --query <file.excalidraw>` on a made-up home); the page posted
its findings through the `kb` message handler to stdout. A1 works, so the A1′ try (0.18 ESM
through an import map) was skipped.

**Bundle.** `tools/fetch-excalidraw.sh` takes `@excalidraw/excalidraw@0.17.6`, `react@18.3.1`
and `react-dom@18.3.1` from registry.npmjs.org, checks each tarball against a pinned SHA-256
and against npm's `dist.integrity`, and keeps the production UMD files, Excalidraw's
`excalidraw-assets/` (5 fonts, the vendor chunk it loads at start, the ru-RU locale; English is
built in) and the licenses: 16 files, 4.4 MB (4,559,653 bytes), in `web/excalidraw/vendor/`.
The vendor chunk (2.9 MB) is not optional: the bundle imports it at load. The npm tarball of
Excalidraw has no LICENSE file; the script writes the repository's MIT text. The app bundles
`web/excalidraw` as `AKit.app/Contents/Resources/excalidraw/`, served as `akit-web://app/…`.
`EXCALIDRAW_ASSET_PATH` is `akit-web://app/vendor/` (Excalidraw appends `excalidraw-assets/…`).

| # | Question | Answer | Evidence |
|---|---|---|---|
| 1 | Does `[[note]]` survive 0.17.6's link editor? | **Yes**, so no fallback is needed (`akit:note/…` also survives) | The editor and the open path run `normalizeLink`: trim, `"` → `&quot;`, then `sanitizeUrl`, which only rewrites `javascript:`, `data:` and `vbscript:` schemes. Typed into the editor (⌘K, Enter): `[[billing#Invoices\|Billing]]`, `[[payments/billing]]`, `akit:note/payments/billing` were stored unchanged; `link` fields set in the file survive `restore` and `serializeAsJSON` |
| 2 | Can `onLinkOpen` call `preventDefault` and post to Swift? | **Yes** | Each open posted `{type: "linkOpen", link, elementId, elementType}` (e.g. `[[order-to-billing]]` from the arrow `arr-events`); `window.open` was called 0 times, the page stayed at `akit-web://app/index.html`, 0 navigations were cancelled |
| 3 | Do fonts load offline? | **Yes** | The scheme handler served only `akit-web://app/…` files (page, scripts, the vendor chunk, `Assistant-*.woff2`, `Virgil.woff2` once text is drawn); `document.fonts` shows them `loaded`. WebKit lists no `performance` resource entries for a custom scheme, so the served list comes from the handler. `fetch("https://example.com/")` fails twice over: CSP `connect-src` and, with the CSP relaxed to `*`, the content rule list. Refused: `%2e%2e` paths, `..%2f`, a missing file, another host (4 of 4). Once, right after a fresh build, Assistant 500/700 reported `error` at the first check and `loaded` later; a font answer delayed 2–3 s reproduces the `error` |
| 4 | How does a user open a link? | **Edit mode: the link icon** at the element's top-right corner (cursor turns to a hand), or the link in the popup of a **selected** element. A click on the block only selects it. **View mode** (`viewModeEnabled`): a click anywhere on the block or arrow opens it | Synthetic pointer events: icon → 1 `linkOpen`; block centre → 0 (selected); popup anchor click → 1; view mode block centre → 1, arrow middle → 1. In the code: `isPointHittingLink` is false for a selected element, true on the whole element in view mode, else only on the icon |
| 5 | Which CSP do the workers need? | **None**: no worker starts. The smallest policy that works: `default-src akit-web:; img-src akit-web: data:; style-src akit-web: 'unsafe-inline'` | The main bundle has no `new Worker`; the vendor chunk's three (pica, image compression via `data:`/`blob:`) serve image import, which is off. Without `img-src data:`: "img-src blocked data" (cursors, icons). Without `style-src 'unsafe-inline'`: 220 violations and no fonts (Excalidraw injects `<style>`). Scripts need no `'unsafe-inline'`: the page has no inline script. The policy is sent as a response header by the scheme handler |
| 6 | Do drafts from `@swiftlysingh/excalidraw-cli` 1.5.0 (MIT) work in 0.17.6? | **They load, with gaps** | A DSL draft (`[Orders API] -> "events" -> [Billing]`) and a JSON one (`{nodes, edges}`): both `restore` and draw. Arrows are bound at both ends (`startBinding`/`endBinding.elementId`), the edge label is bound text (`containerId` = the arrow). Node labels are **free text**, not bound to their box (`containerId` null; the box's `boundElements` lists only the arrow). Ids from JSON input survive (`blk-orders`); DSL ids are random. The file says `version: 2`, `source: "https://github.com/swiftlysingh/excalidraw-cli"`. It is written for a newer Excalidraw: `fontFamily: 5` (Excalifont, unknown to 0.17.6, drawn in a fallback font), bindings with `mode`/`fixedPoint` and no `gap`, `index`, `elbowed`, `autoResize` (the last three dropped by 0.17.6's `restore`). A `link` in JSON input is dropped. So 2.1 must name a block by its own `link` or by overlapping text, and a draft gets its links after import |

Fixtures for 2.1 (made in the running canvas with `convertToExcalidrawElements` and saved with
`serializeAsJSON(…, "local")`, so `source` is `akit-web://app`) are in
`AKitCore/Tests/AKitKnowledgeTests/Fixtures/`: `base/areas/payments/maps/overview.excalidraw`
(blocks `blk-orders` `[[orders-api]]` and `blk-billing` `[[billing]]` with bound labels; arrow
`arr-events` bound at both ends, label "events", link `[[order-to-billing]]`; the unbound arrow
`arr-loose`; `blk-detail` linking `[[maps/billing-detail]]`), `…/maps/billing-detail.excalidraw`
(the same notes as `[[payments/orders-api]]` and `[[billing]]`, arrow `arr-invoices` labelled
"invoice requests", a block without a link, a link back to `[[maps/overview]]`), the three notes
from the demo base, and `cli-draft.excalidraw` (the raw JSON draft). The fixture base has no
`.git`, which can't be committed inside this repo. Decided in 2.1: the read commands accept
`--base PATH` for a folder with `areas/` and no git (`KnowledgeBase.isReadable`); every write
still needs a base with git (`isBase`) and is refused there.

How 2.2a shows a map: a click in the list's Maps opens it in place of the note panel, in view mode
(`viewModeEnabled`, from `window.akitOptions`, which AKit sets with a user script before the page's
scripts). Excalidraw opens a link on a click anywhere on the element only when its canvas is at least
730 px wide; narrower, it counts as a phone and opens links only from the small link icon. So in view
mode the bridge finds the clicked element itself (the topmost element with a link whose box holds the
point, shapes before arrows; a drag of more than 4 px is a pan) and posts `linkOpen`; Excalidraw's
own `onLinkOpen` is only prevented. A note link opens that note beside the map, a map link that map,
an `http(s)` link the default browser. A synthetic AppKit click does not reach a web view, so
snapshots (`--click` on the canvas) send pointer events into the page (`akitClick`).

How 2.2b saves a map: in Edit the bridge posts one `serializeAsJSON(…, "local")` string 800 ms after
the last change, only when its hash differs from the last one posted, with the map id it was loaded
under (a change still waiting when another map loads goes out under its own id). A load hashes its
own serialization (again 100 ms later, once Excalidraw has applied the app state) without posting,
so opening never dirties a map (N4). Swift writes those bytes with
`KnowledgeWrite.saveChecked`: only while the file still hashes to what AKit read or last wrote,
else "Changed on disk: Reload / Keep Mine" (Keep Mine backs up the disk copy with `Backup.save`).
Saved maps join the commit queue ("Edit maps: …"). Close Map, a base switch, the quit flush and the
Update flush first take the change still waiting (`akitTakeUnsaved`, the N5 routine). Found on the
way: `NSApp.terminate` called from a main-actor task hangs, because `.terminateLater` waits in a
nested event loop for the flush, which needs the main actor; Update now terminates from the run
loop (`perform(_:with:afterDelay:)`).

How 2.3 renames (`KnowledgeRename.swift`, R3): every `[[…]]` and `akit:note|map/…` token in the notes
and every JSON `"link"` string value in the maps that resolves to the old id gets a new value with its
alias, `#heading`, extension and form kept and its path as long as before when that still resolves
(else the full id). Every link in the base is resolved before and after on the planned contents; only
the planned ones may change target, and each changed map must parse to the expected (element id,
target) pairs. A refusal throws with the planned diff; `apply` flushes the queue, checks no file
changed since the plan, writes (putting back what it wrote on failure), moves the file and commits
once ("Rename note A to B, N links in M files"). NEW is a name in the same folder, or for a note
area/name (not into a `maps/` folder). In the app the open map force-posts first ("Save the open map
first" when that fails), the rename is planned again on the saved files, and open tabs follow.
A dragged note becomes a rectangle with its title as the bound label and the shortest link that
resolves to it from the map (`akitAddLinkedBlock`); the web view gives up its own drop types so
SwiftUI's drop destination gets the drag. Relations come from `MapGraph.relations(of:)`.

How 2.1 reads a map (`ExcalidrawFile`, `MapGraph`): a block is a live shape whose `link`
resolves to a note (P1, from the map's path); its label is its bound text or, in a CLI draft,
the free text whose centre lies inside it. An arrow bound at both ends to blocks is an edge
(kind = its bound label, flow = the note its own link names); any other arrow, also one bound
to a shape without a note, is listed as unbound. A shape linking a map is a jump. A file that
isn't a JSON scene is listed with its error, never thrown. The maps of the sample base come
from `KnowledgeSeed` (not from `tools/demo-home.sh`, as 2.3 first planned).
