import AKitBrain
import AKitFoundation
import AKitKnowledge
import AKitLab
import Foundation

/// `akit kb`: the knowledge base (docs/design/knowledge.md). Agents run the read commands; the
/// person-only ones (U1, K22) are marked so in the help, and an agent runs them only when the user
/// asked for that action in the session.
extension AKitCLI {
    static let knowledgeUsage = """
    akit kb: the knowledge base, notes and maps of the systems around a repository
    (docs/design/knowledge.md). A base is a folder per world (by default
    ~/.akit/local/knowledge/<world>; akit kb path sets another, like one in an Obsidian vault),
    a local git repo that never has a remote: areas/<area>/ holds notes (Markdown) and maps.

    Read (agents may run these):
      akit kb areas [--json] [--base PATH|WORLD]
                                        The areas with their note and map counts
      akit kb notes [AREA] [--json] [--base PATH|WORLD]
                                        The notes (of one area): id, kind and title. An id is the
                                        path under areas/ without .md, like payments/orders-api
      akit kb kinds [--json] [--base PATH|WORLD]
                                        The kinds of notes and the fields of each, from kb.yaml in
                                        the base (the defaults when it has none)
      akit kb area AREA [--json] [--base PATH|WORLD]
                                        An area's settings from areas/AREA/area.yaml: title,
                                        description, projects (git remotes, ~/ paths, globs)
      akit kb maps [AREA] [--json] [--base PATH|WORLD]
                                        The maps (.excalidraw) of an area or of all: blocks (shapes
                                        linked to a note), arrows between them, unbound arrows, and
                                        the maps each one links to
      akit kb relations NOTE [--json] [--base PATH|WORLD]
                                        The arrows to and from a note on every map: from, kind (the
                                        arrow's label), to, flow (the note the arrow links), map
      akit kb search QUERY [--area A] [--limit 10] [--max-tokens N] [--json] [--scrub] [--base PATH|WORLD]
                                        The best sections of notes with every word of QUERY (BM25:
                                        a lower score is better): note, heading, snippet and the
                                        notes one arrow away on a map. Only areas/, never inbox/
      akit kb show NOTE [--section H] [--max-tokens N] [--json] [--scrub] [--base PATH|WORLD]
                                        A note: title, kind, repo, path, files, its folder on this
                                        Mac (local: path:, a ~/ repo:, or the clone of repo:'s
                                        remote) and its sections (only H with --section), cut to
                                        --max-tokens (default 4000).
                                        --scrub masks secrets, e-mails and your own patterns as
                                        AKit Review's context pack does (its kb tools use it)
      akit kb index [--rebuild] [--json] [--base PATH|WORLD]
                                        Bring the search index (.akit-index.sqlite in the base,
                                        git-ignored) up to the files, or build it again. search
                                        does it itself; "stale": true means another process holds
                                        the index and the answer comes from its last state
      akit kb neighbors NOTE [--depth 1|2] [--max-tokens N] [--json] [--base PATH|WORLD]
                                        The arrows to and from a note on every map, from the index
                                        (with --depth 2 also those of the notes one arrow away)
      akit kb context [FOLDER] [--max-tokens N] [--json] [--base PATH|WORLD]
                                        The card to read at the start of a task about systems:
                                        the project's focus area (FOLDER, default the current one),
                                        its notes with a title, one line and their folder on this
                                        Mac ([~/…], local in JSON), the arrows touching them and
                                        their neighbours in other areas; at most 4000 tokens
                                        unless --max-tokens
      akit kb focus [FOLDER] [--json] [--base PATH|WORLD]
                                        The focus area of a project and why: the choice in
                                        focus.json, an area.yaml that names its remote or folder,
                                        or a note whose repo: is its remote
      akit kb lint [--json] [--base PATH|WORLD]
                                        Check the base: broken and ambiguous links, map blocks with
                                        no note, unbound arrows, maps that don't parse (errors and
                                        warnings), repo: not among the known projects, files: and
                                        ~/ paths that don't exist; hints for a kind not in kb.yaml
                                        and a block of an unrelated area; in requirement notes a
                                        scenario ID defined twice, a malformed item or test link,
                                        an ID no note defines, a linked test the local copy lacks.
                                        --json: {base, findings: [{rule, severity, file, element,
                                        link, message, fix}], counts}
      akit kb scenarios [NOTE] [--work-item ID] [--status S] [--json] [--base PATH|WORLD]
                                        The rules (R-…), scenarios (SC-…) and open questions
                                        (OPEN-…) of the gherkin blocks of NOTE, or of every note:
                                        status, level, journey, rule, ADO work items, the linked
                                        tests (# test: repo · file · name). --work-item keeps the
                                        items whose own comment line names that ADO ID, --status
                                        those with that status. --json: {base, note, items: [{id,
                                        kind, feature, number, title, status, level, journey, rule,
                                        workItems, sources, tests: [{repo, path, names, line}],
                                        note, line}]}
      akit kb board FOLDER [--json] [--base PATH|WORLD]
                                        The board of an area or a folder in it (spikes/odstoupeni
                                        od smlouvy): its task notes (kind: task) in the columns
                                        todo, doing, review, done, each in the order of its
                                        title's number, with its ADO ID, rules, the work items it
                                        depends on (their note and status, when the base has one)
                                        and whether one of those isn't done. A card whose ado: or
                                        status: is missing or wrong is under "check fields".
                                        Moving a card sets the note's status:. --json: {base,
                                        folder, columns: [{status, title, cards: [{note, title,
                                        number, ado, status, depends: [{ado, note, number,
                                        status}], rule, problems}]}], unsorted: [card]}
      akit kb decisions (FOLDER | --ado ID) [--json] [--base PATH|WORLD]
                                        The decisions saved for a feature: the ## Topic sections of
                                        FOLDER/decisions.md (FOLDER: a folder under areas/, like
                                        spikes/odstoupeni od smlouvy; --ado ID: the folder of the
                                        work item's task note, ado: ID, or of a note named "ID …").
                                        Read them when a task on the feature starts. --json: {base,
                                        folder, workItemNote, note, path, exists, decisions:
                                        [{topic, text}]}
      akit kb history NOTE|MAP [REV] [--limit N] [--json] [--base PATH|WORLD]
                                        Every version of a note or a map from the base's git,
                                        renames followed, newest first: hash, date, the commit's
                                        message; created, changed, edits not committed yet. A
                                        removed one by its id. With REV (a hash from the list),
                                        that version's text. --json: {base, history: {kind, id,
                                        path, exists, pending, created, changed, versions:
                                        [{commit, short, date, message, path, change, from}]}}
      akit kb inbox [--json] [--base PATH|WORLD]
                                        The proposals waiting in inbox/ for the person: id, kind
                                        (note, arrow or map), target, reason, created, author, and the
                                        checks run now (secret, target, links, arrow: passed,
                                        warning or failed), and the check model's marks
      akit kb check ID [--model M] [--json] [--base PATH|WORLD]
                                        Ask the check model (Settings → Knowledge check model, or
                                        --model provider/model) through Pi whether a proposal
                                        repeats a note, contradicts a map arrow or has a broken
                                        link. One model call under the sending policy, the monthly
                                        limit and the send log (purpose kb-check). It only marks:
                                        the marks are kept in inbox/.<id>.check.json and shown by
                                        kb inbox; it never accepts or rejects. --json: {id, model,
                                        marks: [{kind, note, edge, link, message}], candidates}

    Propose (agents: the only way an agent changes the base; the person accepts or rejects):
      akit kb propose --note AREA/NAME (--file F | --stdin) [--set KEY=VALUE]… [--attach IMAGE]…
                      [--reason T] [--author NAME] [--json] [--base PATH|WORLD]
                                        Propose a change of a note, written only to
                                        inbox/<date>-<slug>.md (never committed). For an existing
                                        note the text is ## Heading blocks (each replaces that
                                        section or is added at the end) or the whole note, starting
                                        with its # title or frontmatter (it replaces the note; the
                                        note's frontmatter stays when the text has none). A note
                                        that doesn't exist yet gets the whole text, in a new area
                                        too (created on Accept). --set changes frontmatter
                                        properties. --attach brings an image (png, jpg, gif, webp,
                                        heic, svg, pdf; at most 20 MB; its name letters, digits,
                                        . _ -) that the text shows as ![caption](assets/NAME): it
                                        waits in inbox/<id>.assets/, and Accept copies it into
                                        assets/ beside the note, in the note's commit. Prints the
                                        diff Accept would write. Refused: a path outside areas/, a
                                        secret, a broken [[link]], an image no link shows or a
                                        link to an image neither attached nor in assets/.
                                        --json: {id, path, kind, target, checks, diff, images}
      akit kb propose --arrow "A -kind-> B" [--map MAP] [--reason T] [--author NAME] [--json]
                                        Propose an arrow between two notes (on the map MAP): the
                                        person draws it on the map in the app
      akit kb propose --map AREA/NAME (--file F.excalidraw | --stdin) [--reason T] [--author NAME]
                      [--json] [--base PATH|WORLD]
                                        Propose a map drawn by an agent (excalidraw-cli create …):
                                        the draft is copied to inbox/<id>.excalidraw beside the
                                        proposal (never committed). Label blocks with note names:
                                        on Accept, in the app, each block whose label names one
                                        note gets its [[link]]. An existing map is replaced (the
                                        Inbox shows the blocks and arrows that change); a new area
                                        is created on Accept. Refused: a file that isn't an
                                        Excalidraw scene, a secret in its text, a path outside areas/

    Save decisions (agents run it when the user asked to save decisions, as /decide and ⌥K in Pi
    and /akit:decide in Claude Code do; written at once, no proposal):
      akit kb decide (FOLDER | --ado ID) (--file F | --stdin) [--drop TOPIC]… [--json] [--base PATH|WORLD]
                                        Save decisions in FOLDER/decisions.md (made when missing)
                                        and commit at once. The text is ## Topic blocks, each
                                        replacing the saved decision with that heading or added;
                                        --drop removes one. The checks of kb propose (a secret, a
                                        broken [[link]]); an existing note is backed up
                                        (~/.akit/local/backups/knowledge/). --json: {base, folder,
                                        note, path, created, changed, saved, dropped, backup, diff}

    Write (for a person only: an agent runs these only when the user asked for that action in
    this session; otherwise it proposes or asks):
      akit kb init [--world NAME | --base PATH]
                                        For a person only. Create a base: areas/, inbox/, .gitignore,
                                        git without a remote, a first commit, in the world's folder
                                        (see kb path). NAME defaults to this Mac's kind (work or
                                        personal). Refused inside the brain, in a synced folder
                                        (iCloud Drive, Dropbox, Google Drive), in a repo with a remote
      akit kb path [WORLD] [--set PATH | --move PATH | --reset] [--json]
                                        For a person only. Shows where the base of WORLD (default:
                                        this Mac's kind) lives, kept on this Mac in
                                        ~/.akit/local/knowledge/bases.json. --set makes PATH the base
                                        (an empty folder, an Obsidian vault or a base already; the old
                                        one stays as it is); --move commits the pending edits, then
                                        moves the base there; --reset goes back to the default folder
      akit kb new-note AREA NAME [--group G] [--kind K] [--base PATH|WORLD]
                                        For a person only. Create areas/AREA/NAME.md (with --group,
                                        areas/AREA/G/NAME.md; # NAME, and kind: K in the
                                        frontmatter) and commit it at once
      akit kb add-folder FOLDER --area AREA [--name NAME] [--description T] [--yes] [--json] [--base PATH|WORLD]
                                        For a person only. A note for a folder on this Mac: another
                                        repository (kind service, repo: its origin remote) or a folder
                                        without git like a local wiki (kind folder), with path: ~/…
                                        and a line from --description, else the README's first line.
                                        Agents find the folder in kb context and kb show ("on this
                                        Mac"). Without --yes it shows the note; --yes writes it and
                                        commits at once (kb.yaml gets the kind when it lacks it)
      akit kb new-map AREA NAME [--base PATH|WORLD]
                                        For a person only. Create areas/AREA/maps/NAME.excalidraw
                                        (an empty map) and commit it at once
      akit kb edit NOTE (--file F | --stdin) [--set KEY=VALUE]… [--yes] [--json] [--base PATH|WORLD]
                                        For a person only. Change an existing note at once, without
                                        a proposal: the text is what kb propose takes (## Heading
                                        blocks, or the whole note). Without --yes it shows the
                                        diff; --yes commits the pending edits, backs the note up
                                        (~/.akit/local/backups/knowledge/), writes it and commits.
                                        Refused: a note that doesn't exist, a secret, a broken
                                        [[link]]. --json: {base, note, path, changed, written,
                                        backup, diff}
      akit kb set NOTE KEY=VALUE… [--unset KEY]… [--json] [--base PATH|WORLD]
                                        For a person only. Set or remove frontmatter properties of a
                                        note (kind=flow, owner=team-a, files=[a.ts, b.ts]), one line
                                        each, every other byte kept, and commit it at once
      akit kb kinds add NAME [--fields a,b] | fields NAME a,b | remove NAME | rename OLD NEW
                                        For a person only. Change the kinds in kb.yaml and commit at
                                        once. rename also rewrites kind: in every note of that
                                        kind, all or nothing, in one commit. remove leaves notes as
                                        they are (their kind is then unknown)
      akit kb area AREA [--title T] [--description D] [--project P]… [--remove-project P]…
                                        For a person only. Change areas/AREA/area.yaml and commit it
                                        at once. P is a git remote, a ~/ path or a glob
      akit kb focus [FOLDER] --set AREA | --clear [--json] [--base PATH|WORLD]
                                        For a person only. Choose the area a project's sessions
                                        start from and the base it is in (kept on this Mac in
                                        ~/.akit/local/knowledge/focus.json, not in the base): the
                                        project's kb commands and agents then read that base. Or
                                        clear the choice to go back to area.yaml and repo:
      akit kb rename NOTE|MAP NEW [--yes] [--json] [--base PATH|WORLD]
                                        For a person only. Rename a note or a map (NEW: a name in the
                                        same folder, or for a note area/name) and rewrite every link
                                        to it in notes and maps, keeping aliases and #headings. All
                                        or nothing: refused, with the planned diff, when another link
                                        would change its target or a map wouldn't parse. Pending
                                        edits are committed first, then the rename in one commit.
                                        Without --yes it only shows the plan
      akit kb accept ID [--yes] [--json] [--base PATH|WORLD]
                                        For a person only. Accept a proposal of inbox/: shows the
                                        diff; with --yes commits the pending edits, backs the note
                                        up (~/.akit/local/backups/knowledge/), writes it and
                                        commits it in one commit that also removes the proposal.
                                        An arrow proposal is drawn in the app, and a map proposal
                                        is accepted in the app: they write nothing, say so and
                                        exit 2
      akit kb check-model [MODEL [THINKING]] [--harness pi|claude-code]
                                        For a person only. Show or set the check model of kb check:
                                        the harness (default pi; each keeps its own model), a model
                                        from the harness's own list (pi --list-models; Claude
                                        Code's models), by default the GPT-6 Luna Pi lists or
                                        haiku, and its thinking (default low),
                                        kept in ~/.akit/lab/settings.json; the same as Settings →
                                        Knowledge check model
      akit kb reject ID [--yes] [--json] [--base PATH|WORLD]
                                        For a person only. Move a proposal to the Trash. Without
                                        --yes it only shows what would go
      akit kb rm NOTE|MAP|AREA [--yes] [--json] [--base PATH|WORLD]
                                        For a person only. Move a note, a map or a whole area to
                                        the Trash and commit the removal at once. Without --yes it
                                        only shows what would go. Proposals in inbox/ are rejected,
                                        not removed
      akit kb restore NOTE|MAP REV [--yes] [--json] [--base PATH|WORLD]
                                        For a person only. Put a note or a map back as it was in
                                        the version REV (kb history), a removed one too. Without
                                        --yes it shows the diff; --yes commits the pending edits,
                                        backs the file up (~/.akit/local/backups/knowledge/),
                                        writes it and commits "Restore …": a new version, so a
                                        restore is undone the same way
      akit kb pi-template [--yes] [--json] [--brain PATH]
                                        For a person only. Add a short section about the base to
                                        the brain's core layer for Pi only (templates/kb-pi.md,
                                        sent to AGENTS.md when target == pi), commit it in the
                                        brain, then run akit apply --home: Pi's AGENTS.md gets it,
                                        ~/.claude/CLAUDE.md doesn't. Pending edits of the base are
                                        committed first. Run again, it says "already set". Without
                                        --yes it only shows the diff
      akit kb seed [--world NAME] [--json]
                                        For a person only. Write the sample base: a separate base
                                        (world sample unless named) with made-up notes that show
                                        every feature, committed. Run again, it updates an older
                                        sample base that has no changes of yours
      akit kb seed --remove [--world NAME | --base PATH|WORLD] [--yes] [--json]
                                        For a person only. Move the whole sample base to the Trash.
                                        Refused for a base that is not a sample one (no
                                        .akit-seed.json). Without --yes it only shows what would go

    Which base (--base, else in this order): the current project's entry in
    ~/.akit/local/knowledge/focus.json, the only base, the base named like this Mac's kind. With
    no base, the read commands say so (--json: {"base": null, "reason": "no base"}) and exit 0.
    The read commands also read --base PATH when PATH has areas/ but no git; changes need git.
    """

    static func knowledge(_ arguments: [String], env: HarnessEnvironment, cwd: URL, projectsRoot: URL,
                          out: (String) -> Void, trash: (URL) throws -> URL? = Trash.move,
                          input: () -> Data = { Data() }) async throws -> Int32 {
        var args = Arguments(arguments)
        if args.flag("--help") || args.flag("-h") || args.isEmpty {
            out(knowledgeUsage)
            return 0
        }
        let json = args.flag("--json")
        let baseOption = args.value("--base")
        let command = args.positional()
        func chosen() async throws -> KnowledgeBase? {
            do {
                // Reads take a folder with areas/ and no git too (test fixtures); `writable` needs git.
                return try await KnowledgeBase.choose(option: baseOption, folder: cwd, env: env, projectsRoot: projectsRoot, forReading: true)
            } catch {
                throw Failure(message: error.message)
            }
        }
        switch command {
        case "areas", "notes":
            let area = command == "notes" ? args.positional() : nil
            try args.finish()
            guard let base = try await chosen() else { return noBase(json: json, out: out) }
            if command == "areas" {
                let areas = base.areas()
                if json {
                    out(encode(AreasAnswer(base: base.root.path, areas: areas)))
                } else {
                    out(areas.isEmpty ? "No areas in \(FileWalk.tilde(base.root, home: env.homeDirectory)) yet."
                        : areas.map { area in
                            "\(area.name)  \(count(area.notes, "note")), \(count(area.maps, "map"))" + (area.title.map { "  \($0)" } ?? "")
                        }.joined(separator: "\n"))
                }
                return 0
            }
            let notes: [KnowledgeBase.NoteEntry]
            do { notes = try base.notes(area: area) } catch { throw Failure(message: error.message) }
            if json {
                out(encode(NotesAnswer(base: base.root.path, area: area, notes: notes)))
            } else {
                out(notes.isEmpty ? "No notes\(area.map { " in \($0)" } ?? "") yet."
                    : notes.map { [$0.id, $0.kind ?? "-", $0.title].joined(separator: "  ") }.joined(separator: "\n"))
            }
            return 0
        case "init":
            let world = args.value("--world")
            // The base is refused inside the brain the app and the command use, not only the default one.
            let brain = try args.value("--brain").map { resolve($0, cwd: cwd, env: env) } ?? Brain.root(env: env)
            try args.finish()
            if json { throw Failure(message: "--json doesn't go with akit kb init.") }
            if world != nil, baseOption != nil { throw Failure(message: "Use --world NAME or --base PATH, not both.") }
            let base: KnowledgeBase
            do {
                if let baseOption {
                    base = try await KnowledgeBase.create(at: resolve(baseOption, cwd: cwd, env: env), env: env, brainRoot: brain)
                } else {
                    let name = world ?? MachineProfile.load(home: env.homeDirectory).kind.rawValue
                    base = try await KnowledgeBase.create(world: name, env: env, brainRoot: brain)
                }
            } catch {
                throw Failure(message: error.message)
            }
            out("""
                Created the knowledge base \(FileWalk.tilde(base.root, home: env.homeDirectory)): areas/, inbox/, git without a remote, committed.
                Add a note: akit kb new-note AREA NAME [--kind K]
                """ + (KnowledgeBase.syncWarning(folder: base.root, home: env.homeDirectory).map { "\nWarning: \($0)" } ?? ""))
            return 0
        case "new-note":
            let kind = args.value("--kind"), group = args.value("--group")
            guard let area = args.positional(), let name = args.positional() else {
                throw Failure(message: "Use: akit kb new-note AREA NAME [--group G] [--kind K] [--base PATH|WORLD]")
            }
            try args.finish()
            if json { throw Failure(message: "--json doesn't go with akit kb new-note.") }
            let base = try await writable(chosen)
            let path: String
            do { path = try await base.newNote(area: area, group: group, name: name, kind: kind, env: env) } catch { throw Failure(message: error.message) }
            out("Created \(FileWalk.tilde(base.root.appending(path: path), home: env.homeDirectory)), committed.")
            return 0
        case "add-folder":
            let area = args.value("--area"), name = args.value("--name"), description = args.value("--description")
            let yes = args.flag("--yes")
            guard let folder = args.positional(), let area else {
                throw Failure(message: "Use: akit kb add-folder FOLDER --area AREA [--name NAME] [--description T] [--yes] [--json] [--base PATH|WORLD]")
            }
            try args.finish()
            let base = try await writable(chosen)
            let plan: KnowledgeFolderNote
            var kindAdded = false
            do {
                plan = try base.plan(folder: resolve(folder, cwd: cwd, env: env), area: area, name: name, description: description,
                                     home: env.homeDirectory)
                if yes { kindAdded = try await base.addFolder(plan, env: env).kindAdded }
            } catch {
                throw Failure(message: error.message)
            }
            if json {
                out(encode(AddFolderAnswer(base: base.root.path, file: base.notePath(plan.note), plan: plan, written: yes, kindAdded: kindAdded)))
            } else if yes {
                out("Created \(base.notePath(plan.note)) for \(plan.path), committed." + (kindAdded ? " kb.yaml got the kind \(plan.kind)." : ""))
            } else {
                out("Would create \(base.notePath(plan.note)) and commit it:\n\n\(plan.text)\nRun again with --yes to do it.")
            }
            return 0
        case "lint":
            let brain = try args.value("--brain").map { resolve($0, cwd: cwd, env: env) } ?? Brain.root(env: env)
            try args.finish()
            guard let base = try await chosen() else { return noBase(json: json, out: out) }
            let projects = KnowledgeLint.Projects.find(home: env.homeDirectory, projectsRoot: projectsRoot, brainRoot: brain)
            let findings = KnowledgeLint.run(base, projects: projects, home: env.homeDirectory)
            if json {
                out(encode(KnowledgeLint.Answer(base: base.root.path, findings: findings)))
            } else if findings.isEmpty {
                out("No findings in \(FileWalk.tilde(base.root, home: env.homeDirectory)).")
            } else {
                let counts = KnowledgeLint.counts(findings)
                out(findings.map { finding in
                    "\(finding.severity.rawValue)  \(finding.rule.rawValue)  \(finding.file)" + (finding.element.map { "  \($0)" } ?? "")
                        + "\n    \(finding.message)" + (finding.fix.map { "\n    fix: \($0)" } ?? "")
                }.joined(separator: "\n") + "\n\(count(counts.error, "error")), \(count(counts.warning, "warning")), \(count(counts.hint, "hint")).")
            }
            return 0
        case "scenarios":
            let workItem = args.value("--work-item"), status = args.value("--status")
            let name = args.positional()
            try args.finish()
            guard let base = try await chosen() else { return noBase(json: json, out: out) }
            var items: [KnowledgeScenarios.Item]
            var noteID: String?
            if let name {
                let id: String
                do { id = try base.noteID(name) } catch { throw Failure(message: error.message) }
                guard let note = KnowledgeNote.load(base.noteFile(id)) else { throw Failure(message: "Can't read the note \(id).") }
                items = KnowledgeScenarios.parse(note.text, note: id).items
                noteID = id
            } else {
                items = KnowledgeScenarios.all(in: base)
            }
            items = KnowledgeScenarios.filter(items, workItem: workItem, status: status)
            if json {
                out(encode(KnowledgeScenarios.Answer(base: base.root.path, note: noteID, items: items)))
            } else if items.isEmpty {
                out("No rules, scenarios or open questions" + (noteID.map { " in \($0)" } ?? "") + ".")
            } else {
                out(items.map { item in
                    var line = [item.id, item.status ?? "-", item.level ?? "", item.journey ? "journey" : "", item.rule ?? ""]
                        .filter { !$0.isEmpty }.joined(separator: "  ")
                    if !item.workItems.isEmpty { line += "  ADO " + item.workItems.joined(separator: ", ") }
                    line += "  " + (item.title ?? "(no title)")
                    return ([line] + item.tests.map { "    test: \($0.repo) · \($0.path) · \($0.name)" }).joined(separator: "\n")
                }.joined(separator: "\n"))
            }
            return 0
        case "board":
            guard let name = args.positional() else { throw Failure(message: "Use: akit kb board FOLDER [--json] [--base PATH|WORLD]") }
            try args.finish()
            guard let base = try await chosen() else { return noBase(json: json, out: out) }
            let board: KnowledgeTask.Board
            do { board = try base.board(folder: name) } catch { throw Failure(message: error.message) }
            if json {
                out(encode(board))
            } else if board.cards.isEmpty {
                out("No task notes (kind: task) in \(board.folder).")
            } else {
                func line(_ card: KnowledgeTask.Card) -> String {
                    var text = "  " + (card.ado.map { $0 + "  " } ?? "") + card.title
                    if !card.rule.isEmpty { text += "  " + card.rule.joined(separator: ", ") }
                    let waits = card.depends.filter { $0.note != nil && $0.open }.map { [$0.number.map { "(\($0))" }, $0.ado].compactMap(\.self).joined(separator: " ") }
                    if !waits.isEmpty { text += "\n    waits for " + waits.joined(separator: ", ") }
                    return ([text] + card.problems.map { "    check: \($0)" }).joined(separator: "\n")
                }
                var parts = [board.folder]
                for column in board.columns { parts.append("\(column.title) (\(column.cards.count))" + column.cards.map { "\n" + line($0) }.joined()) }
                if !board.unsorted.isEmpty { parts.append("Check fields (\(board.unsorted.count))" + board.unsorted.map { "\n" + line($0) }.joined()) }
                out(parts.joined(separator: "\n"))
            }
            return 0
        case "search", "show", "index":
            return try await knowledgeSearch(command!, &args, json: json, base: chosen, env: env, projectsRoot: projectsRoot, out: out)
        case "maps", "relations", "new-map":
            return try await knowledgeMaps(command!, &args, json: json, base: chosen, env: env, out: out)
        case "neighbors", "context", "focus":
            return try await knowledgeFocus(command!, &args, json: json, baseOption: baseOption, cwd: cwd, env: env,
                                            projectsRoot: projectsRoot, out: out)
        case "path":
            return try await knowledgePath(&args, json: json, cwd: cwd, env: env, out: out)
        case "kinds":
            return try await knowledgeKinds(&args, json: json, base: chosen, env: env, out: out)
        case "set":
            return try await knowledgeSet(&args, json: json, base: chosen, env: env, out: out)
        case "history", "restore":
            return try await knowledgeHistory(command!, &args, json: json, base: chosen, env: env, out: out)
        case "edit":
            return try await knowledgeEdit(&args, json: json, base: chosen, cwd: cwd, env: env, out: out, input: input)
        case "decisions":
            return try await knowledgeDecisions(&args, json: json, base: chosen, out: out)
        case "decide":
            return try await knowledgeDecide(&args, json: json, base: chosen, cwd: cwd, env: env, out: out, input: input)
        case "area":
            return try await knowledgeArea(&args, json: json, base: chosen, env: env, out: out)
        case "rm":
            let yes = args.flag("--yes")
            guard let name = args.positional() else { throw Failure(message: "Use: akit kb rm NOTE|MAP|AREA [--yes] [--json] [--base PATH|WORLD]") }
            try args.finish()
            let base = try await writable(chosen)
            let item: KnowledgeBase.Item
            do {
                item = try base.item(name)
                if yes { try await base.moveToTrash(item, env: env, trash: trash) }
            } catch {
                throw Failure(message: error.message)
            }
            if json {
                out(encode(RemoveAnswer(base: base.root.path, item: item, removed: yes)))
            } else {
                out(yes ? "Moved the \(item.kind.rawValue) \(item.id) (\(item.path)) to the Trash, committed."
                    : "Would move the \(item.kind.rawValue) \(item.id) (\(item.path)) to the Trash and commit the removal. Run again with --yes to do it.")
            }
            return 0
        case "rename":
            let yes = args.flag("--yes")
            guard let name = args.positional(), let new = args.positional() else {
                throw Failure(message: "Use: akit kb rename NOTE|MAP NEW [--yes] [--json] [--base PATH|WORLD]")
            }
            try args.finish()
            let base = try await writable(chosen)
            let plan: KnowledgeRename
            do {
                plan = try base.planRename(name, to: new)
                if yes { try await base.apply(plan, env: env) }
            } catch {
                throw Failure(message: error.message)
            }
            if json {
                out(encode(RenameAnswer(base: base.root.path, rename: plan, renamed: yes)))
            } else {
                let links = plan.linkCount == 1 ? "1 link" : "\(plan.linkCount) links"
                out((yes ? "Renamed the \(plan.kind.rawValue) \(plan.from) to \(plan.to) and \(links), committed:"
                    : "Would rename the \(plan.kind.rawValue) \(plan.from) to \(plan.to) and \(links), then commit. Run again with --yes to do it:")
                    + "\n" + plan.diff)
            }
            return 0
        case "pi-template":
            let yes = args.flag("--yes")
            let root = try args.value("--brain").map { resolve($0, cwd: cwd, env: env) } ?? Brain.root(env: env)
            try args.finish()
            guard let brain = Brain.load(from: root) else {
                throw Failure(message: "No brain at \(FileWalk.tilde(root, home: env.homeDirectory)). Create one first: akit init")
            }
            let edit: LayerEditor.FileEdit
            do {
                edit = try KnowledgePiTemplate.plan(brain: brain)
                if yes { try await KnowledgePiTemplate.apply(edit, base: try? await chosen(), brain: brain, env: env) }
            } catch {
                throw Failure(message: error.message)
            }
            let state = edit.isEmpty ? "already set" : yes ? "written" : "would write"
            if json {
                out(encode(PiTemplateAnswer(brain: brain.root.path, layer: edit.layer, template: edit.template,
                                            state: state, diff: edit.diff)))
                return 0
            }
            let path = "layers/\(edit.layer)/templates/\(edit.template)"
            if edit.isEmpty {
                out("The Pi template is already set: \(path), listed for AGENTS.md when target == pi. Nothing changed."
                    + " If Pi's AGENTS.md doesn't have it yet, run `akit apply --home`.")
            } else if yes {
                out("Wrote \(path) to the core layer for Pi only, committed in the brain:\n\(edit.diff)\nNow run `akit apply --home`: it puts the section into Pi's AGENTS.md.")
            } else {
                out("Would write \(path) to the core layer for Pi only and commit it in the brain. Run again with --yes to do it:\n\(edit.diff)")
            }
            return 0
        case "check", "check-model":
            return try await knowledgeCheck(command!, &args, json: json, base: chosen, env: env, out: out)
        case "propose", "inbox", "accept", "reject":
            return try await knowledgeInbox(command!, &args, json: json, base: chosen, cwd: cwd, env: env, out: out, trash: trash, input: input)
        case "seed":
            return try await knowledgeSeed(&args, json: json, baseOption: baseOption, base: chosen, env: env, out: out, trash: trash)
        default:
            throw Failure(message: "Unknown command “kb \(command ?? "")”. Run akit kb --help.")
        }
    }

    /// The base for a write, or the error that says to create one. A folder with `areas/` but no
    /// git, which the read commands accept, is refused: every write commits.
    static func writable(_ base: () async throws -> KnowledgeBase?) async throws -> KnowledgeBase {
        guard let base = try await base() else {
            throw Failure(message: "No knowledge base on this Mac. Create one first: akit kb init [--world NAME]")
        }
        guard KnowledgeBase.isBase(base.root) else {
            throw Failure(message: "\(base.root.path) has areas/ but no git, so it can only be read; a change needs a base (akit kb init --base PATH).")
        }
        return base
    }

    /// `kb maps [AREA]`, `kb relations NOTE` (read) and `kb new-map AREA NAME` (person only).
    private static func knowledgeMaps(_ command: String, _ args: inout Arguments, json: Bool, base chosen: () async throws -> KnowledgeBase?,
                                      env: HarnessEnvironment, out: (String) -> Void) async throws -> Int32 {
        if command == "new-map" {
            guard let area = args.positional(), let name = args.positional() else {
                throw Failure(message: "Use: akit kb new-map AREA NAME [--base PATH|WORLD]")
            }
            try args.finish()
            if json { throw Failure(message: "--json doesn't go with akit kb new-map.") }
            let base = try await writable(chosen)
            let path: String
            do { path = try await base.newMap(area: area, name: name, env: env) } catch { throw Failure(message: error.message) }
            out("Created \(FileWalk.tilde(base.root.appending(path: path), home: env.homeDirectory)), committed.")
            return 0
        }
        let name = args.positional()
        if command == "relations", name == nil { throw Failure(message: "Use: akit kb relations NOTE [--json] [--base PATH|WORLD]") }
        try args.finish()
        guard let base = try await chosen() else { return noBase(json: json, out: out) }
        if command == "maps" {
            let graph: MapGraph
            do { graph = try base.mapGraph(area: name) } catch { throw Failure(message: error.message) }
            if json {
                out(encode(MapsAnswer(base: base.root.path, area: name, maps: graph.maps.map(MapSummary.init))))
            } else {
                out(graph.maps.isEmpty ? "No maps\(name.map { " in \($0)" } ?? "") yet." : graph.maps.map { map in
                    "\(map.id)  " + (map.error.map { "can't be read: \($0)" }
                        ?? "\(count(map.blocks.count, "block")), \(count(map.edges.count, "arrow")), \(map.unbound.count) unbound"
                        + (map.jumps.isEmpty ? "" : ", jumps to " + map.jumps.map(\.map).joined(separator: ", ")))
                }.joined(separator: "\n"))
            }
            return 0
        }
        let note: String, relations: [MapGraph.Edge]
        do {
            note = try base.noteID(name!)
            relations = try base.mapGraph().relations(of: note)
        } catch {
            throw Failure(message: error.message)
        }
        if json {
            out(encode(RelationsAnswer(base: base.root.path, note: note, relations: relations)))
        } else {
            out(relations.isEmpty ? "No map has an arrow to or from \(note)." : relations.map(edgeLine).joined(separator: "\n"))
        }
        return 0
    }

    /// `kb search QUERY`, `kb show NOTE` and `kb index` (read, for agents; K19, K20).
    private static func knowledgeSearch(_ command: String, _ args: inout Arguments, json: Bool, base chosen: () async throws -> KnowledgeBase?,
                                        env: HarnessEnvironment, projectsRoot: URL, out: (String) -> Void) async throws -> Int32 {
        func number(_ name: String, _ fallback: Int) throws -> Int {
            guard let text = args.value(name) else { return fallback }
            guard let value = Int(text), value > 0 else { throw Failure(message: "\(name) takes a whole number above 0, not “\(text)”.") }
            return value
        }
        let maxTokens = try number("--max-tokens", Budget.defaultTokens)
        let home = env.homeDirectory
        // --scrub: what AKit Review's kb tools hand the model goes through the pack's scrubber.
        let own = command != "index" && args.flag("--scrub") ? LabSettings.load(env: env).scrub : nil
        func emit(_ text: String) { out(own.map { Scrubber.scrub(text, own: $0).text } ?? text) }
        switch command {
        case "search":
            let area = args.value("--area"), limit = try number("--limit", 10)
            guard let query = args.positional() else {
                throw Failure(message: "Use: akit kb search QUERY [--area A] [--limit 10] [--max-tokens N] [--json] [--base PATH|WORLD]")
            }
            try args.finish()
            guard let base = try await chosen() else { return noBase(json: json, out: out) }
            let answer: KnowledgeIndex.SearchAnswer
            do { answer = try KnowledgeIndex(base: base).search(query, area: area, limit: limit, maxTokens: maxTokens) } catch {
                throw Failure(message: error.message)
            }
            if json {
                emit(encode(answer))
            } else {
                var lines = answer.results.isEmpty ? ["No section of \(FileWalk.tilde(base.root, home: home)) has every word of “\(query)”."]
                    : answer.results.map { hit in
                        "\(hit.note)" + (hit.heading.map { "  ## \($0)" } ?? "") + "  \(hit.score)\n    \(hit.snippet)"
                            + (hit.neighbors.isEmpty ? "" : "\n    next to: " + hit.neighbors.joined(separator: ", "))
                    }
                if answer.stale { lines.append("(Another process is updating the index: these come from its last state.)") }
                emit(lines.joined(separator: "\n"))
            }
            return 0
        case "show":
            let section = args.value("--section")
            guard let name = args.positional() else {
                throw Failure(message: "Use: akit kb show NOTE [--section H] [--max-tokens N] [--json] [--base PATH|WORLD]")
            }
            try args.finish()
            guard let base = try await chosen() else { return noBase(json: json, out: out) }
            let answer: KnowledgeIndex.ShowAnswer
            let systems = try local(env: env, projectsRoot: projectsRoot)
            do { answer = try KnowledgeIndex(base: base).show(name, section: section, maxTokens: maxTokens, local: systems) } catch {
                throw Failure(message: error.message)
            }
            if json {
                emit(encode(answer))
            } else {
                let front = answer.frontmatter
                let facts = [front.kind.map { "kind: \($0)" }, front.repo.map { "repo: \($0)" }, front.path.map { "path: \($0)" },
                             front.files.isEmpty ? nil : "files: " + front.files.joined(separator: ", "),
                             front.local.map { "on this Mac: \($0)" }].compactMap(\.self)
                var parts = ["# \(answer.title)  (\(answer.note))" + (facts.isEmpty ? "" : "\n" + facts.joined(separator: "  "))]
                parts += answer.sections.map { section in (section.heading.map { "## \($0)\n" } ?? "") + section.text }
                if answer.truncated { parts.append("(Cut to \(maxTokens) tokens: ask for one --section, or a larger --max-tokens.)") }
                emit(parts.joined(separator: "\n\n"))
            }
            return 0
        default:
            let rebuild = args.flag("--rebuild")
            try args.finish()
            guard let base = try await chosen() else { return noBase(json: json, out: out) }
            let index = KnowledgeIndex(base: base)
            let status: KnowledgeIndex.Status
            do { status = try index.refresh(rebuild: rebuild) } catch { throw Failure(message: error.message) }
            if json {
                out(encode(status))
            } else {
                out((status.stale ? "Another process is updating the index; as it is now: " : status.rebuilt ? "Built the index: " : "The index is up to date: ")
                    + "\(count(status.notes, "note")), \(count(status.maps, "map")), \(count(status.chunks, "section")) in "
                    + FileWalk.tilde(index.file, home: home) + ".")
            }
            return 0
        }
    }

    /// Where the notes' systems are on this Mac (K27): the projects lint knows, found once per command.
    private static func local(env: HarnessEnvironment, projectsRoot: URL) throws -> KnowledgeLocal {
        let projects = KnowledgeLint.Projects.find(home: env.homeDirectory, projectsRoot: projectsRoot, brainRoot: try Brain.root(env: env))
        return KnowledgeLocal(projects: projects, home: env.homeDirectory)
    }

    /// `kb neighbors NOTE`, `kb context [FOLDER]` (read, for agents; K5, K19) and `kb focus
    /// [FOLDER]` with its person-only `--set AREA` / `--clear`.
    private static func knowledgeFocus(_ command: String, _ args: inout Arguments, json: Bool, baseOption: String?, cwd: URL,
                                       env: HarnessEnvironment, projectsRoot: URL, out: (String) -> Void) async throws -> Int32 {
        let home = env.homeDirectory
        let maxText = args.value("--max-tokens"), depthText = args.value("--depth")
        let set = args.value("--set"), clear = args.flag("--clear")
        let name = args.positional()
        try args.finish()
        let maxTokens: Int
        if let maxText {
            guard command != "focus", let value = Int(maxText), value > 0 else {
                throw Failure(message: command == "focus" ? "--max-tokens doesn't go with akit kb focus."
                    : "--max-tokens takes a whole number above 0, not “\(maxText)”.")
            }
            maxTokens = value
        } else {
            maxTokens = Budget.defaultTokens
        }
        if command != "focus", set != nil || clear { throw Failure(message: "--set and --clear go with akit kb focus.") }
        if command != "neighbors", depthText != nil { throw Failure(message: "--depth goes with akit kb neighbors.") }
        if command == "neighbors", name == nil {
            throw Failure(message: "Use: akit kb neighbors NOTE [--depth 1|2] [--max-tokens N] [--json] [--base PATH|WORLD]")
        }
        if set != nil, clear { throw Failure(message: "Use --set AREA or --clear, not both.") }
        let depth = Int(depthText ?? "1") ?? 0
        guard depth == 1 || depth == 2 else { throw Failure(message: "--depth is 1 or 2, not “\(depthText ?? "")”.") }
        // context and focus name a project folder (default: the current one); it also picks the base.
        let folder = command == "neighbors" ? cwd : name.map { resolve($0, cwd: cwd, env: env) } ?? cwd
        if command != "neighbors", !FileWalk.isDirectory(folder) { throw Failure(message: "No folder \(folder.path).") }
        let found: KnowledgeBase?
        do {
            found = try await KnowledgeBase.choose(option: baseOption, folder: folder, env: env, projectsRoot: projectsRoot, forReading: true)
        } catch {
            throw Failure(message: error.message)
        }
        guard let base = found else { return noBase(json: json, out: out) }
        let index = KnowledgeIndex(base: base)
        switch command {
        case "neighbors":
            let answer: KnowledgeIndex.NeighborsAnswer
            do { answer = try index.neighbors(name!, depth: depth, maxTokens: maxTokens) } catch { throw Failure(message: error.message) }
            if json {
                out(encode(answer))
            } else {
                var lines = answer.edges.isEmpty ? ["No map has an arrow to or from \(answer.note)."] : answer.edges.map(edgeLine)
                if answer.truncated { lines.append("(Cut to \(maxTokens) tokens: ask for a larger --max-tokens.)") }
                if answer.stale { lines.append("(Another process is updating the index: these come from its last state.)") }
                out(lines.joined(separator: "\n"))
            }
            return 0
        case "context":
            let focus = await base.focus(folder: folder, env: env, projectsRoot: projectsRoot)
            let answer: KnowledgeIndex.ContextAnswer
            let systems = try local(env: env, projectsRoot: projectsRoot)
            do { answer = try index.context(focus: focus.choice.area, maxTokens: maxTokens, local: systems) } catch {
                throw Failure(message: error.message)
            }
            if json {
                out(encode(answer))
            } else {
                guard let area = answer.focus else {
                    out("No area of \(FileWalk.tilde(base.root, home: home)) names this project (its remote or folder). See akit kb areas.")
                    return 0
                }
                var lines = ["Focus: \(area) (\(focus.choice.source?.rawValue ?? "-"))"]
                lines += answer.systems.map { "\($0.note)  \($0.title)" + ($0.line.isEmpty ? "" : ": \($0.line)") + ($0.local.map { "  [\($0)]" } ?? "") }
                lines += answer.relations.map { "\($0.from) → \($0.to)" + ($0.kind.map { "  \"\($0)\"" } ?? "") }
                if answer.truncated { lines.append("(Cut to \(maxTokens) tokens: ask for a larger --max-tokens.)") }
                if answer.stale { lines.append("(Another process is updating the index: these come from its last state.)") }
                out(lines.joined(separator: "\n"))
            }
            return 0
        default:
            var (project, choice) = await base.focus(folder: folder, env: env, projectsRoot: projectsRoot)
            if set != nil || clear {
                if let set, !base.areas().contains(where: { $0.name == set.precomposedStringWithCanonicalMapping }) {
                    throw Failure(message: "No area “\(set)” in \(base.root.path). Areas: \(base.areas().map(\.name).joined(separator: ", ")).")
                }
                do {
                    try KnowledgeBase.Focus.load(home: home)
                        .setting(area: set?.precomposedStringWithCanonicalMapping, project: project, in: base).save(home: home)
                } catch {
                    throw Failure(message: error.message)
                }
                choice = await base.focus(folder: folder, env: env, projectsRoot: projectsRoot).choice
            }
            if json {
                out(encode(FocusAnswer(base: base.root.path, project: project, focus: choice.area, source: choice.source?.rawValue)))
            } else {
                let what = choice.area.map { "\($0) (\(choice.source?.rawValue ?? "-"))" } ?? "none (no area names its remote or folder)"
                out("\(project): focus \(what)" + (set != nil ? "; set in ~/.akit/local/knowledge/focus.json." : clear ? "; your choice is cleared." : ""))
            }
            return 0
        }
    }

    /// `kb path [WORLD]` and its person-only changes `--set`, `--move`, `--reset` (K25).
    private static func knowledgePath(_ args: inout Arguments, json: Bool, cwd: URL, env: HarnessEnvironment,
                                      out: (String) -> Void) async throws -> Int32 {
        let home = env.homeDirectory
        let set = args.value("--set"), move = args.value("--move"), reset = args.flag("--reset")
        let brain = try args.value("--brain").map { resolve($0, cwd: cwd, env: env) } ?? Brain.root(env: env)
        let world = args.positional() ?? MachineProfile.load(home: home).kind.rawValue
        try args.finish()
        if [set != nil, move != nil, reset].filter(\.self).count > 1 { throw Failure(message: "Use one of --set PATH, --move PATH and --reset.") }
        guard KnowledgeBase.validWorld(world) else {
            throw Failure(message: "“\(world)” can't name a world: use letters, digits, - and _ (like work or personal).")
        }
        // Not `resolve`: its standardizedFileURL turns an existing /private/tmp/… into /tmp/…, and
        // the folder is kept as typed (links are not followed).
        func folder(_ path: String) -> URL {
            (path.hasPrefix("~") || path.hasPrefix("/") ? env.expand(path) : cwd.appending(path: path)).standardized
        }
        var report: String?
        do {
            if let set {
                let change = try await KnowledgeBase.setFolder(world: world, to: folder(set), env: env, brainRoot: brain)
                let path = FileWalk.tilde(change.base.root, home: home)
                report = (change.created ? "Created the knowledge base of \(world) in \(path) (git without a remote, committed)"
                    : "The base of \(world) is now \(path)") + "; kept in ~/.akit/local/knowledge/bases.json."
                    + (change.previous.map { " The old base \(FileWalk.tilde($0, home: home)) stays as it is and is no longer used." } ?? "")
            } else if let move {
                let from = KnowledgeBase.root(world: world, home: home)
                let base = try await KnowledgeBase.move(world: world, to: folder(move), env: env, brainRoot: brain)
                report = "Moved the base of \(world) from \(FileWalk.tilde(from, home: home)) to \(FileWalk.tilde(base.root, home: home))."
            } else if reset {
                let old = KnowledgeBase.root(world: world, home: home)
                let folder = try KnowledgeBase.resetFolder(world: world, home: home)
                report = "The base of \(world) is the default folder again: \(FileWalk.tilde(folder, home: home))"
                    + (KnowledgeBase.isBase(folder) ? "." : " (no base there yet: akit kb init --world \(world)).")
                    + (KnowledgeBase(root: old) == KnowledgeBase(root: folder) ? "" : " \(FileWalk.tilde(old, home: home)) stays as it is.")
            }
        } catch {
            throw Failure(message: error.message)
        }
        let root = KnowledgeBase(root: KnowledgeBase.root(world: world, home: home)).root
        let answer = PathAnswer(world: world, path: root.path, configured: KnowledgeBase.isConfigured(world: world, home: home),
                                isBase: KnowledgeBase.isBase(root), vault: Obsidian.vault(containing: root)?.standardized.path,
                                defaultPath: KnowledgeBase(root: KnowledgeBase.world(world, home: home)).root.path,
                                warning: KnowledgeBase.syncWarning(folder: root, home: home))
        if json {
            out(encode(answer))
        } else if let report {
            out(report + (answer.warning.map { "\nWarning: \($0)" } ?? ""))
        } else {
            var lines = ["\(world): \(FileWalk.tilde(root, home: home))"
                + (answer.configured ? " (set on this Mac in ~/.akit/local/knowledge/bases.json)" : " (the default folder)")]
            if !answer.isBase { lines.append("No base there yet (a person creates one with akit kb init --world \(world)).") }
            if let vault = answer.vault { lines.append("In the Obsidian vault \(FileWalk.tilde(URL(filePath: vault), home: home)).") }
            if let warning = answer.warning { lines.append("Warning: \(warning)") }
            out(lines.joined(separator: "\n"))
        }
        return 0
    }

    /// `kb seed` and `kb seed --remove` (person only, K26).
    private static func knowledgeSeed(_ args: inout Arguments, json: Bool, baseOption: String?, base chosen: () async throws -> KnowledgeBase?,
                                      env: HarnessEnvironment, out: (String) -> Void, trash: (URL) throws -> URL?) async throws -> Int32 {
        let home = env.homeDirectory
        let remove = args.flag("--remove"), yes = args.flag("--yes")
        let world = args.value("--world")
        try args.finish()
        if world != nil, baseOption != nil { throw Failure(message: "Use --world NAME or --base PATH|WORLD, not both.") }
        guard remove else {
            if baseOption != nil { throw Failure(message: "akit kb seed names its base with --world NAME (default \(KnowledgeSeed.world)).") }
            if yes { throw Failure(message: "--yes goes with akit kb seed --remove.") }
            let outcome: KnowledgeSeed.Outcome
            do { outcome = try await KnowledgeSeed.seed(world: world ?? KnowledgeSeed.world, env: env, trash: trash) } catch {
                throw Failure(message: error.message)
            }
            let path = FileWalk.tilde(outcome.base.root, home: home)
            if json {
                out(encode(SeedAnswer(base: outcome.base.root.path, world: outcome.base.name, seedVersion: KnowledgeSeed.version,
                                      status: outcome.status.rawValue, files: outcome.files)))
            } else {
                switch outcome.status {
                case .created: out("Created the sample base \(path) (seed v\(KnowledgeSeed.version), \(count(outcome.files.count, "file"))), committed.\nSee it: akit kb areas --base \(outcome.base.name)")
                case .updated: out("Updated the sample base \(path) to seed v\(KnowledgeSeed.version), committed.")
                case .unchanged: out("The sample base \(path) is up to date (seed v\(KnowledgeSeed.version)).")
                }
            }
            return 0
        }
        let base: KnowledgeBase
        if baseOption != nil {
            base = try await writable(chosen)
        } else {
            let name = world ?? KnowledgeSeed.world
            base = KnowledgeBase(root: KnowledgeBase.root(world: name, home: home), world: name)
            guard KnowledgeBase.isBase(base.root) else {
                throw Failure(message: "No sample base of the world \(name) at \(FileWalk.tilde(base.root, home: home)).")
            }
        }
        guard KnowledgeSeed.marker(of: base) != nil else {
            throw Failure(message: "\(FileWalk.tilde(base.root, home: home)) is not a sample base (it has no \(KnowledgeSeed.markerName)), so AKit doesn't remove it. Remove notes or areas with akit kb rm.")
        }
        if yes {
            do { try KnowledgeSeed.remove(base, home: home, trash: trash) } catch { throw Failure(message: error.message) }
        }
        let path = FileWalk.tilde(base.root, home: home)
        if json {
            out(encode(SeedRemoveAnswer(base: base.root.path, world: base.world, removed: yes)))
        } else {
            out(yes ? "Moved the sample base \(path) to the Trash."
                : "Would move the sample base \(path) (the whole folder) to the Trash. Run again with --yes to do it.")
        }
        return 0
    }

    /// `kb propose` (agents), `kb inbox` (read), `kb accept` and `kb reject` (person only) (K14, P3).
    private static func knowledgeInbox(_ command: String, _ args: inout Arguments, json: Bool, base chosen: () async throws -> KnowledgeBase?,
                                       cwd: URL, env: HarnessEnvironment, out: (String) -> Void, trash: (URL) throws -> URL?,
                                       input: () -> Data) async throws -> Int32 {
        let home = env.homeDirectory
        switch command {
        case "propose":
            let note = args.value("--note"), arrow = args.value("--arrow"), map = args.value("--map")
            let file = args.value("--file"), stdin = args.flag("--stdin")
            let reason = args.value("--reason"), author = args.value("--author")
            let sets = args.values("--set"), attached = args.values("--attach")
            try args.finish()
            let usage = "Use: akit kb propose --note AREA/NAME (--file F | --stdin) [--set KEY=VALUE]… [--attach IMAGE]… [--reason T] [--json], akit kb propose --arrow \"A -kind-> B\" [--map MAP] [--reason T] [--json], or akit kb propose --map AREA/NAME (--file F.excalidraw | --stdin) [--reason T] [--json]"
            guard [note, arrow].compactMap(\.self).count == 1 || (note == nil && arrow == nil && map != nil) else { throw Failure(message: usage) }
            if file != nil, stdin { throw Failure(message: "Use --file F or --stdin, not both.") }
            if note == nil, !attached.isEmpty { throw Failure(message: "--attach goes with --note: only a note proposal brings images.") }
            let images = try attached.map { path in
                let url = resolve(path, cwd: cwd, env: env)
                guard let data = try? Data(contentsOf: url) else { throw Failure(message: "Can't read \(url.path).") }
                return KnowledgeInbox.Image(name: url.lastPathComponent, data: data)
            }
            let change: KnowledgeInbox.Draft.Change
            if note == nil, arrow == nil, let map {
                if !sets.isEmpty { throw Failure(message: "A map proposal has no properties. \(usage)") }
                let data: Data
                if let file {
                    let url = resolve(file, cwd: cwd, env: env)
                    guard let read = try? Data(contentsOf: url) else { throw Failure(message: "Can't read \(url.path).") }
                    data = read
                } else if stdin {
                    data = input()
                } else {
                    throw Failure(message: "Give the draft: --file F.excalidraw or --stdin. \(usage)")
                }
                change = .map(map, draft: data)
            } else if let arrow {
                if file != nil || stdin || !sets.isEmpty { throw Failure(message: "An arrow proposal has no text or properties. \(usage)") }
                change = .arrow(arrow, map: map)
            } else {
                if map != nil { throw Failure(message: "--map goes with --arrow.") }
                change = .note(note!, body: try noteText(file: file, stdin: stdin, cwd: cwd, env: env, input: input),
                               set: try settings(sets))
            }
            // The harness, when the agent didn't name itself: Claude Code sets CLAUDECODE.
            let harness = author ?? (env.variables["CLAUDECODE"].flatMap { $0.isEmpty ? nil : "claude" })
            let base = try await writable(chosen)
            let proposal: KnowledgeProposal, checks: [KnowledgeInbox.Check]
            do { (proposal, checks) = try base.propose(.init(change, reason: reason, author: harness, images: images)) } catch {
                throw Failure(message: error.message)
            }
            // A note proposal shows what Accept would write (K39).
            let diff = proposal.kind == .note ? (try? base.planAccept(proposal))?.diff : nil
            let waiting = images.map { KnowledgeInbox.imagesPath(of: proposal.id) + "/" + $0.name }
            if json {
                out(encode(ProposeAnswer(id: proposal.id, path: proposal.path, kind: proposal.kind.rawValue, target: proposal.target, checks: checks,
                                         draft: proposal.kind == .map ? KnowledgeInbox.draftPath(of: proposal.id) : nil, diff: diff,
                                         images: waiting)))
            } else {
                let marks = checks.filter { $0.status != .passed || $0.message != nil }.map { "  \($0.name): \($0.message ?? $0.status.rawValue)" }
                let draft = proposal.kind == .map ? " The draft is \(KnowledgeInbox.draftPath(of: proposal.id)); the person accepts it in Knowledge → Inbox." : ""
                let beside = waiting.isEmpty ? "" : " The images wait in \(KnowledgeInbox.imagesPath(of: proposal.id))/."
                out(([proposal.id, "Proposed in \(proposal.path), for the person to accept or reject (not committed).\(draft)\(beside)"] + marks
                    + (diff.map { ["Accept would write:", $0] } ?? [])).joined(separator: "\n"))
            }
            return 0
        case "inbox":
            try args.finish()
            guard let base = try await chosen() else { return noBase(json: json, out: out) }
            let entries = base.proposals()
            if json {
                out(encode(InboxAnswer(base: base.root.path, proposals: entries)))
            } else if entries.isEmpty {
                out("No proposals in \(FileWalk.tilde(base.inboxFolder, home: home)).")
            } else {
                out(entries.map { entry in
                    let what = entry.arrow.map { "arrow \($0.text)" + ($0.map.map { " on \($0)" } ?? "") }
                        ?? "\(entry.kind?.rawValue ?? "unknown") \(entry.target ?? "-")"
                    let marks = entry.checks.filter { $0.status != .passed }.map { "\n    \($0.status.rawValue) \($0.name): \($0.message ?? "")" }
                    let model = entry.modelCheck.map { check in
                        check.marks.map { "\n    mark \($0.kind.rawValue): \($0.message)" }.joined()
                            + (check.stale ? "\n    (the marks are from before the proposal changed: akit kb check \(entry.id))" : "")
                    } ?? ""
                    let images = entry.images.isEmpty ? "" : "\n    images: \(entry.images.joined(separator: ", "))"
                    return "\(entry.id)  \(what)" + (entry.reason.map { "\n    \($0)" } ?? "") + images + marks.joined() + model
                }.joined(separator: "\n"))
            }
            return 0
        default:
            let yes = args.flag("--yes")
            guard let id = args.positional() else { throw Failure(message: "Use: akit kb \(command) ID [--yes] [--json] [--base PATH|WORLD]") }
            try args.finish()
            let base = try await writable(chosen)
            let proposal: KnowledgeProposal
            do { proposal = try base.proposal(id) } catch { throw Failure(message: error.message) }
            if command == "reject" {
                if yes {
                    do { try await base.reject(proposal, env: env, trash: trash) } catch { throw Failure(message: error.message) }
                }
                if json {
                    out(encode(RejectAnswer(base: base.root.path, id: proposal.id, path: proposal.path, rejected: yes)))
                } else {
                    out(yes ? "Moved the proposal \(proposal.id) (\(proposal.path)) to the Trash."
                        : "Would move the proposal \(proposal.id) (\(proposal.path)) to the Trash. Run again with --yes to do it.")
                }
                return 0
            }
            guard proposal.kind == .note else {
                let message = proposal.kind == .map ? KnowledgeInbox.mapMessage : KnowledgeInbox.arrowMessage(proposal)
                out(json ? encode(AcceptAnswer(base: base.root.path, id: proposal.id, kind: proposal.kind.rawValue, note: nil, path: nil,
                                               newArea: false, accepted: false, backup: nil, diff: nil, message: message)) : message)
                return 2
            }
            let plan: KnowledgeInbox.Plan
            var backup: URL?
            do {
                plan = try base.planAccept(proposal)
                if yes { backup = try await base.accept(plan, env: env).backup }
            } catch {
                throw Failure(message: error.message)
            }
            let newImages = plan.images.filter(\.new).map(\.path)
            let images = newImages.isEmpty ? "" : " and \(newImages.count) image\(newImages.count == 1 ? "" : "s") (\(newImages.joined(separator: ", ")))"
            if json {
                out(encode(AcceptAnswer(base: base.root.path, id: proposal.id, kind: proposal.kind.rawValue, note: plan.note, path: plan.notePath,
                                        newArea: plan.newArea, accepted: yes, backup: backup?.path, diff: plan.diff, message: nil,
                                        images: plan.images)))
            } else if yes {
                out("Accepted \(proposal.id): wrote \(plan.notePath)" + (plan.newArea ? " (a new area)" : "") + images
                    + ", committed; the proposal is removed." + (backup.map { " Backup: \(FileWalk.tilde($0, home: home))." } ?? "") + "\n" + plan.diff)
            } else {
                out("Would write \(plan.notePath)" + (plan.newArea ? " (a new area)" : "") + images
                    + " and commit it, removing the proposal \(proposal.id). Run again with --yes to do it:\n" + plan.diff)
            }
            return 0
        }
    }

    /// `kb check ID` (agent read: one model call through the sending policy, K15) and
    /// `kb check-model [MODEL [THINKING]]` (person only).
    private static func knowledgeCheck(_ command: String, _ args: inout Arguments, json: Bool, base chosen: () async throws -> KnowledgeBase?,
                                       env: HarnessEnvironment, out: (String) -> Void) async throws -> Int32 {
        if command == "check-model" {
            let harnessName = args.value("--harness")
            let model = args.positional(), thinking = args.positional()
            try args.finish()
            let settings = LabSettings.load(env: env)
            let current = KnowledgeCheckModel.agent(settings: settings)
            guard model != nil || harnessName != nil else {
                let available = await LabRuns.models(for: current.harness, env: env)
                let shown = current.model.isEmpty
                    ? LabAgent(harness: current.harness, model: KnowledgeCheckModel.defaultModel(for: current.harness, available: available) ?? "",
                               effort: current.effort, mode: .call)
                    : current
                out(json ? encode(CheckModelAnswer(shown)) : "Knowledge check model: \(KnowledgeCheckModel.label(shown))"
                    + (current.model.isEmpty ? " (default)" : "") + "\n"
                    + "\(current.harness.title) lists: \(available.isEmpty ? "nothing" : available.joined(separator: ", "))\n"
                    + "Other harness: akit kb check-model --harness \(LabHarness.allCases.map(\.rawValue).joined(separator: "|")) [MODEL [EFFORT]]")
                return 0
            }
            var harness = current.harness
            if let harnessName {
                guard let chosen = LabHarness(rawValue: harnessName) else {
                    throw Failure(message: "--harness is one of \(LabHarness.allCases.map(\.rawValue).joined(separator: ", ")).")
                }
                guard env.findExecutable(chosen.command) != nil else { throw Failure(message: "\(chosen.title) (\(chosen.command)) is not installed.") }
                harness = chosen
            }
            var agent = KnowledgeCheckModel.agent(for: harness, settings: settings)
            if let model {
                let available = await LabRuns.models(for: harness, env: env)
                guard available.contains(model) else {
                    throw Failure(message: "\(model) is not among \(harness.title)'s models: "
                        + (available.isEmpty ? "it lists none." : available.joined(separator: ", ") + "."))
                }
                agent.model = model
            }
            if let thinking { agent.effort = thinking }
            guard harness.efforts.contains(agent.effort) else {
                throw Failure(message: "\(harness == .pi ? "THINKING" : "EFFORT") is one of \(harness.efforts.joined(separator: ", ")).")
            }
            do {
                try LabSettings.update(env: env) { KnowledgeCheckModel.choose(agent, in: &$0) }
            } catch {
                throw Failure(message: error.localizedDescription)
            }
            out(json ? encode(CheckModelAnswer(agent)) : "Knowledge check model: \(KnowledgeCheckModel.label(agent))")
            return 0
        }
        let modelOption = args.value("--model")
        guard let id = args.positional() else { throw Failure(message: "Use: akit kb check ID [--model provider/model] [--json] [--base PATH|WORLD]") }
        try args.finish()
        guard let base = try await chosen() else { return noBase(json: json, out: out) }
        let proposal: KnowledgeProposal
        do { proposal = try base.proposal(id) } catch { throw Failure(message: error.message) }
        var agent = KnowledgeCheckModel.agent(settings: try LabSettings.loadForSending(env: env))
        if let modelOption {
            agent.model = modelOption  // KnowledgeChecker refuses a model the harness doesn't list.
        }
        let outcome: KnowledgeChecker.Outcome
        do { outcome = try await KnowledgeChecker.run(proposal, in: base, agent: agent, env: env) } catch { throw Failure(message: error.message) }
        let (result, candidates, marks) = (outcome.result, outcome.candidates, outcome.result.marks)
        if json {
            out(encode(CheckAnswer(base: base.root.path, id: proposal.id, model: result.model, checked: result.checked, marks: marks,
                                   candidates: candidates)))
        } else {
            let head = "\(proposal.id): checked by \(result.model); " + (marks.isEmpty ? "no marks." : "\(count(marks.count, "mark")):")
            var lines: [String] = [head]
            for mark in marks {
                let subject: String = [mark.note, mark.edge, mark.link].compactMap { $0 }.first.map { " " + $0 } ?? ""
                lines.append("  " + mark.kind.rawValue + subject + ": " + mark.message)
            }
            lines.append("Marks only: the person accepts or rejects (Knowledge → Inbox, or akit kb accept / reject).")
            out(lines.joined(separator: "\n"))
        }
        return 0
    }

    struct CheckModelAnswer: Encodable {
        let harness: String
        let model: String
        let thinking: String

        init(_ agent: LabAgent) { (harness, model, thinking) = (agent.harness.rawValue, agent.model, agent.effort) }
    }

    struct CheckAnswer: Encodable {
        let base: String
        let id: String
        let model: String
        let checked: String
        let marks: [KnowledgeCheck.Mark]
        let candidates: KnowledgeCheck.Candidates
    }

    struct ProposeAnswer: Encodable {
        let id: String
        let path: String
        let kind: String
        let target: String?
        let checks: [KnowledgeInbox.Check]
        /// A map proposal's draft (5.4); left out for the other kinds.
        var draft: String? = nil
        /// A note proposal's diff, what Accept would write (K39); left out for the other kinds.
        var diff: String? = nil
        /// A note proposal's images waiting in `inbox/<id>.assets/` (K47); left out without any.
        var images: [String] = []

        private enum CodingKeys: String, CodingKey { case id, path, kind, target, checks, draft, diff, images }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(id, forKey: .id)
            try container.encode(path, forKey: .path)
            try container.encode(kind, forKey: .kind)
            try container.encode(target, forKey: .target) // null for an arrow on no named map
            try container.encode(checks, forKey: .checks)
            try container.encodeIfPresent(draft, forKey: .draft)
            try container.encodeIfPresent(diff, forKey: .diff)
            if !images.isEmpty { try container.encode(images, forKey: .images) }
        }
    }

    struct HistoryAnswer: Encodable {
        let base: String
        let history: KnowledgeHistory
    }

    struct VersionAnswer: Encodable {
        let base: String
        let id: String
        let version: KnowledgeHistory.Version
        let text: String
    }

    struct RestoreAnswer: Encodable {
        let base: String
        let id: String
        let path: String
        let version: KnowledgeHistory.Version
        let changed: Bool
        /// false without --yes, and when nothing changes.
        let restored: Bool
        let backup: String?
        let diff: String
    }

    struct EditAnswer: Encodable {
        let base: String
        let note: String
        let path: String
        let changed: Bool
        /// false without --yes, and when nothing changes.
        let written: Bool
        let backup: String?
        let diff: String
    }

    struct DecisionsAnswer: Encodable {
        let base: String
        let folder: String
        /// The note `--ado` found the folder by; left out for a folder given by name.
        let workItemNote: String?
        let note: String
        let path: String
        let exists: Bool
        let decisions: [KnowledgeDecisions.Decision]
    }

    struct DecideAnswer: Encodable {
        let base: String
        let folder: String
        let note: String
        let path: String
        /// The folder had no decisions note: this made it.
        let created: Bool
        let changed: Bool
        /// The topics of the text, saved or already there; and those removed.
        let saved: [String]
        let dropped: [String]
        let backup: String?
        let diff: String
    }

    struct InboxAnswer: Encodable {
        let base: String
        let proposals: [KnowledgeInbox.Entry]
    }

    struct AcceptAnswer: Encodable {
        let base: String
        let id: String
        let kind: String
        let note: String?
        let path: String?
        let newArea: Bool
        /// false without --yes, and for an arrow (drawn in the app).
        let accepted: Bool
        let backup: String?
        let diff: String?
        let message: String?
        /// The images Accept writes (or wrote) into the note's `assets/` (K47).
        var images: [KnowledgeInbox.PlannedImage] = []

        private enum CodingKeys: String, CodingKey { case base, id, kind, note, path, newArea, accepted, backup, diff, message, images }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(base, forKey: .base)
            try container.encode(id, forKey: .id)
            try container.encode(kind, forKey: .kind)
            try container.encode(note, forKey: .note)
            try container.encode(path, forKey: .path)
            try container.encode(newArea, forKey: .newArea)
            try container.encode(accepted, forKey: .accepted)
            try container.encode(backup, forKey: .backup)
            try container.encode(diff, forKey: .diff)
            try container.encode(message, forKey: .message)
            try container.encode(images, forKey: .images)
        }
    }

    struct RejectAnswer: Encodable {
        let base: String
        let id: String
        let path: String
        let rejected: Bool
    }

    /// `kb kinds` and its person-only changes `add`, `fields`, `remove`, `rename`.
    private static func knowledgeKinds(_ args: inout Arguments, json: Bool, base chosen: () async throws -> KnowledgeBase?,
                                       env: HarnessEnvironment, out: (String) -> Void) async throws -> Int32 {
        let fieldsOption = args.value("--fields")
        let action = args.positional()
        let first = args.positional(), second = args.positional()
        try args.finish()
        func fields(_ text: String?) -> [String] { (text ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
        guard let action else {
            if fieldsOption != nil { throw Failure(message: "--fields goes with akit kb kinds add NAME.") }
            guard let base = try await chosen() else { return noBase(json: json, out: out) }
            let kinds: KnowledgeKinds
            do { kinds = try base.kinds() } catch { throw Failure(message: error.message) }
            let defaults = !FileManager.default.fileExists(atPath: base.root.appending(path: KnowledgeKinds.fileName).path)
            if json {
                out(encode(KindsAnswer(base: base.root.path, file: KnowledgeKinds.fileName, defaults: defaults, kinds: kinds.kinds)))
            } else {
                out((kinds.kinds.isEmpty ? "No kinds in \(KnowledgeKinds.fileName)." : kinds.kinds.map { kind in
                    kind.name + "  " + (kind.fields.isEmpty ? "-" : kind.fields.joined(separator: ", "))
                }.joined(separator: "\n")) + (defaults ? "\n(the defaults: the base has no \(KnowledgeKinds.fileName))" : ""))
            }
            return 0
        }
        let base = try await writable(chosen)
        var kinds: KnowledgeKinds
        do { kinds = try base.kinds() } catch { throw Failure(message: error.message) }
        let message: String
        var report: String
        do {
            switch (action, first, second) {
            case ("add", let name?, nil):
                kinds = try kinds.adding(name, fields: fields(fieldsOption))
                (message, report) = ("Add kind \(name)", "Added the kind \(name)")
            case ("fields", let name?, let list?) where fieldsOption == nil:
                kinds = try kinds.settingFields(of: name, to: fields(list))
                (message, report) = ("Set the fields of kind \(name)", "Set the fields of \(name)")
            case ("remove", let name?, nil) where fieldsOption == nil:
                kinds = try kinds.removing(name)
                let using = try base.notes().filter { $0.kind == name }.count
                (message, report) = ("Remove kind \(name)", "Removed the kind \(name)"
                    + (using == 0 ? "" : " (\(count(using, "note")) still \(using == 1 ? "has" : "have") kind: \(name))"))
            case ("rename", let old?, let new?) where fieldsOption == nil:
                let paths = try await base.renameKind(old, to: new, env: env)
                kinds = try base.kinds()
                let notes = max(paths.count - 1, 0)
                report = "Renamed the kind \(old) to \(new) in \(KnowledgeKinds.fileName) and \(count(notes, "note")), committed."
                out(json ? encode(KindsAnswer(base: base.root.path, file: KnowledgeKinds.fileName, defaults: false, kinds: kinds.kinds)) : report)
                return 0
            default:
                throw Failure(message: "Use: akit kb kinds [add NAME [--fields a,b] | fields NAME a,b | remove NAME | rename OLD NEW] [--json] [--base PATH|WORLD]")
            }
            try base.save(kinds: kinds)
            try await base.commit([KnowledgeKinds.fileName], message: message, env: env)
        } catch let error as KnowledgeBase.Failure {
            throw Failure(message: error.message)
        }
        out(json ? encode(KindsAnswer(base: base.root.path, file: KnowledgeKinds.fileName, defaults: false, kinds: kinds.kinds))
            : report + ", committed.")
        return 0
    }

    /// `kb set NOTE KEY=VALUE… [--unset KEY]…` (person only).
    /// `kb history NOTE|MAP [REV]` (read) and `kb restore NOTE|MAP REV [--yes]` (person only, K40).
    private static func knowledgeHistory(_ command: String, _ args: inout Arguments, json: Bool, base chosen: () async throws -> KnowledgeBase?,
                                         env: HarnessEnvironment, out: (String) -> Void) async throws -> Int32 {
        let yes = command == "restore" && args.flag("--yes")
        let limit = try command == "history" ? args.value("--limit").map { value in
            guard let number = Int(value), number > 0 else { throw Failure(message: "--limit takes a number above 0.") }
            return number
        } : nil
        let usage = command == "history" ? "Use: akit kb history NOTE|MAP [REV] [--limit N] [--json] [--base PATH|WORLD]"
            : "Use: akit kb restore NOTE|MAP REV [--yes] [--json] [--base PATH|WORLD]"
        guard let name = args.positional() else { throw Failure(message: usage) }
        let rev = args.positional()
        try args.finish()
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        if command == "history" {
            guard let base = try await chosen() else { return noBase(json: json, out: out) }
            do {
                let history = try await base.history(name, limit: rev == nil ? limit : nil, env: env)
                if let rev {
                    let version = try history.version(rev)
                    let text = String(decoding: try await base.contents(of: version, env: env), as: UTF8.self)
                    out(json ? encode(VersionAnswer(base: base.root.path, id: history.id, version: version, text: text)) : text)
                    return 0
                }
                if json {
                    out(encode(HistoryAnswer(base: base.root.path, history: history)))
                    return 0
                }
                var head = [history.created.map { "Created \(formatter.string(from: $0))" }, history.changed.map { "changed \(formatter.string(from: $0))" },
                            count(history.versions.count, "version")].compactMap(\.self).joined(separator: " · ")
                if history.pending { head += " · edits not committed yet (they are with the next commit)" }
                if !history.exists { head += " · removed now (akit kb restore \(history.id) REV brings a version back)" }
                out(([history.id + "  " + history.path, head] + history.versions.map { version in
                    let change = switch version.change {
                    case .added: "  (added)"
                    case .deleted: "  (removed)"
                    case .renamed: "  (renamed from \(version.from ?? "?"))"
                    case .changed: ""
                    }
                    return "\(version.short)  \(formatter.string(from: version.date))  \(version.message)\(change)"
                }).joined(separator: "\n"))
            } catch {
                throw Failure(message: error.message)
            }
            return 0
        }
        guard let rev else { throw Failure(message: usage) }
        let base = try await writable(chosen)
        let plan: KnowledgeRestorePlan
        var backup: URL?
        do {
            plan = try await base.planRestore(name, to: rev, env: env)
            if yes { backup = try await base.restore(plan, env: env) }
        } catch {
            throw Failure(message: error.message)
        }
        let what = "\(plan.history.id) to \(plan.version.short) (\(formatter.string(from: plan.version.date)), \(plan.version.message))"
        if json {
            out(encode(RestoreAnswer(base: base.root.path, id: plan.history.id, path: plan.path, version: plan.version, changed: plan.changes,
                                     restored: yes && plan.changes, backup: backup?.path, diff: plan.diff)))
        } else if !plan.changes {
            out("Nothing changed: \(plan.history.id) is the same as \(plan.version.short) already.")
        } else if yes {
            out("Restored \(what), committed." + (backup.map { " Backup: \(FileWalk.tilde($0, home: env.homeDirectory))." } ?? "")
                + "\n" + plan.diff)
        } else {
            out("Would restore \(what) and commit it. Run again with --yes to do it:\n" + plan.diff)
        }
        return 0
    }

    /// `kb edit NOTE (--file F | --stdin) [--set KEY=VALUE]… [--yes]` (person only, K39): an
    /// existing note changed at once, the diff shown first.
    private static func knowledgeEdit(_ args: inout Arguments, json: Bool, base chosen: () async throws -> KnowledgeBase?,
                                      cwd: URL, env: HarnessEnvironment, out: (String) -> Void, input: () -> Data) async throws -> Int32 {
        let file = args.value("--file"), stdin = args.flag("--stdin"), yes = args.flag("--yes")
        let sets = args.values("--set")
        guard let name = args.positional() else {
            throw Failure(message: "Use: akit kb edit NOTE (--file F | --stdin) [--set KEY=VALUE]… [--yes] [--json] [--base PATH|WORLD]")
        }
        try args.finish()
        if file != nil, stdin { throw Failure(message: "Use --file F or --stdin, not both.") }
        let body = try noteText(file: file, stdin: stdin, cwd: cwd, env: env, input: input)
        let settings = try settings(sets)
        let base = try await writable(chosen)
        let plan: KnowledgeInbox.Plan
        var backup: URL?
        do {
            plan = try base.planEdit(name, body: body, set: settings)
            if yes { backup = try await base.edit(plan, env: env) }
        } catch {
            throw Failure(message: error.message)
        }
        let written = yes && plan.changes
        if json {
            out(encode(EditAnswer(base: base.root.path, note: plan.note, path: plan.notePath, changed: plan.changes, written: written,
                                  backup: backup?.path, diff: plan.diff)))
        } else if !plan.changes {
            out("Nothing changed in \(plan.note): it has this text already.")
        } else if yes {
            out("Wrote \(plan.notePath), committed." + (backup.map { " Backup: \(FileWalk.tilde($0, home: env.homeDirectory))." } ?? "")
                + "\n" + plan.diff)
        } else {
            out("Would write \(plan.notePath) and commit it. Run again with --yes to do it:\n" + plan.diff)
        }
        return 0
    }

    /// `kb decisions (FOLDER | --ado ID)` (K46): the decisions saved for a feature.
    private static func knowledgeDecisions(_ args: inout Arguments, json: Bool, base chosen: () async throws -> KnowledgeBase?,
                                           out: (String) -> Void) async throws -> Int32 {
        let ado = args.value("--ado"), name = args.positional()
        try args.finish()
        guard let base = try await chosen() else { return noBase(json: json, out: out) }
        let found = try decisionsFolder(name, ado: ado, in: base, use: "akit kb decisions (FOLDER | --ado ID) [--json] [--base PATH|WORLD]")
        let saved: KnowledgeDecisions.Saved
        do { saved = try base.decisions(in: found.folder) } catch { throw Failure(message: error.message) }
        if json {
            out(encode(DecisionsAnswer(base: base.root.path, folder: saved.folder, workItemNote: found.note, note: saved.note,
                                       path: saved.path, exists: saved.exists, decisions: saved.decisions)))
        } else if saved.decisions.isEmpty {
            out("No decisions saved in \(saved.folder) yet (\(saved.path)).")
        } else {
            out(([saved.path] + saved.decisions.map { "## \($0.topic)\n\($0.text)" }).joined(separator: "\n\n"))
        }
        return 0
    }

    /// `kb decide (FOLDER | --ado ID) (--file F | --stdin) [--drop TOPIC]…` (K46): decisions saved
    /// at once, at the user's request.
    private static func knowledgeDecide(_ args: inout Arguments, json: Bool, base chosen: () async throws -> KnowledgeBase?,
                                        cwd: URL, env: HarnessEnvironment, out: (String) -> Void, input: () -> Data) async throws -> Int32 {
        let file = args.value("--file"), stdin = args.flag("--stdin"), ado = args.value("--ado")
        let drop = args.values("--drop"), name = args.positional()
        try args.finish()
        if file != nil, stdin { throw Failure(message: "Use --file F or --stdin, not both.") }
        let body = try noteText(file: file, stdin: stdin, cwd: cwd, env: env, input: input)
        let base = try await writable(chosen)
        let found = try decisionsFolder(name, ado: ado, in: base,
                                        use: "akit kb decide (FOLDER | --ado ID) (--file F | --stdin) [--drop TOPIC]… [--json] [--base PATH|WORLD]")
        let plan: KnowledgeInbox.Plan
        let backup: URL?
        do {
            plan = try base.planDecisions(in: found.folder, body: body, drop: drop)
            backup = try await base.saveDecisions(plan, env: env)
        } catch {
            throw Failure(message: error.message)
        }
        if json {
            out(encode(DecideAnswer(base: base.root.path, folder: KnowledgeBase.folder(of: plan.note), note: plan.note, path: plan.notePath,
                                    created: plan.original == nil, changed: plan.changes,
                                    saved: KnowledgeNote(text: body).sections.map(\.heading), dropped: drop, backup: backup?.path, diff: plan.diff)))
        } else if !plan.changes {
            out("Nothing changed in \(plan.notePath): it holds these decisions already.")
        } else {
            out("Saved in \(plan.notePath), committed." + (backup.map { " Backup: \(FileWalk.tilde($0, home: env.homeDirectory))." } ?? "")
                + "\n" + plan.diff)
        }
        return 0
    }

    /// The folder `kb decisions` and `kb decide` work on: FOLDER as given, or the folder of `--ado
    /// ID` with the note it was found by.
    private static func decisionsFolder(_ name: String?, ado: String?, in base: KnowledgeBase, use: String) throws -> (folder: String, note: String?) {
        switch (name, ado) {
        case (let name?, nil):
            return (name, nil)
        case (nil, let ado?):
            do {
                let found = try base.folder(ofWorkItem: ado)
                return (found.folder, found.note)
            } catch {
                throw Failure(message: error.message)
            }
        default:
            throw Failure(message: "Use: " + use)
        }
    }

    /// The text of `--file F` or `--stdin`; empty without either.
    private static func noteText(file: String?, stdin: Bool, cwd: URL, env: HarnessEnvironment, input: () -> Data) throws -> String {
        if let file {
            let url = resolve(file, cwd: cwd, env: env)
            guard let data = try? Data(contentsOf: url) else { throw Failure(message: "Can't read \(url.path).") }
            guard let text = String(data: data, encoding: .utf8) else { throw Failure(message: "\(url.path) isn't UTF-8 text.") }
            return text
        }
        if stdin {
            guard let text = String(data: input(), encoding: .utf8) else { throw Failure(message: "The text on stdin isn't UTF-8.") }
            return text
        }
        return ""
    }

    /// `--set KEY=VALUE` pairs.
    private static func settings(_ pairs: [String]) throws -> [KnowledgeProposal.Setting] {
        try pairs.map { pair in
            guard let equals = pair.firstIndex(of: "="), equals != pair.startIndex,
                  !pair[pair.index(after: equals)...].trimmingCharacters(in: .whitespaces).isEmpty else {
                throw Failure(message: "--set \(pair) is not KEY=VALUE (like owner=team-a, or files=[a.ts, b.ts]).")
            }
            return .init(key: String(pair[..<equals]).trimmingCharacters(in: .whitespaces),
                         value: String(pair[pair.index(after: equals)...]).trimmingCharacters(in: .whitespaces))
        }
    }

    private static func knowledgeSet(_ args: inout Arguments, json: Bool, base chosen: () async throws -> KnowledgeBase?,
                                     env: HarnessEnvironment, out: (String) -> Void) async throws -> Int32 {
        let unset = args.values("--unset")
        guard let name = args.positional() else {
            throw Failure(message: "Use: akit kb set NOTE KEY=VALUE… [--unset KEY]… [--base PATH|WORLD]")
        }
        var pairs: [(key: String, value: KnowledgeNote.PropertyValue)] = []
        while let pair = args.positional() {
            guard let equals = pair.firstIndex(of: "="), equals != pair.startIndex else {
                throw Failure(message: "“\(pair)” is not KEY=VALUE (like owner=team-a, or files=[a.ts, b.ts]).")
            }
            let value = String(pair[pair.index(after: equals)...])
            guard !value.trimmingCharacters(in: .whitespaces).isEmpty else {
                throw Failure(message: "\(pair) has no value; remove a property with --unset \(pair.dropLast()).")
            }
            pairs.append((String(pair[..<equals]).trimmingCharacters(in: .whitespaces), .parse(value)))
        }
        try args.finish()
        guard !pairs.isEmpty || !unset.isEmpty else { throw Failure(message: "Nothing to set: give KEY=VALUE or --unset KEY.") }
        let base = try await writable(chosen)
        let id: String, path: String, changed: Bool
        do {
            id = try base.noteID(name)
            (path, changed) = try base.setProperties(note: id, set: pairs, unset: unset)
            if changed {
                let keys = pairs.map(\.key) + unset
                try await base.commit([path], message: "Set \(keys.joined(separator: ", ")) of \(id)", env: env)
            }
        } catch {
            throw Failure(message: error.message)
        }
        if json {
            out(encode(SetAnswer(base: base.root.path, note: id, path: path, changed: changed,
                                 properties: KnowledgeNote.load(base.noteFile(id))?.properties ?? [:])))
        } else {
            out(changed ? "Changed \(id) (\(path)), committed." : "Nothing changed in \(id): it has these values already.")
        }
        return 0
    }

    /// `kb area AREA` (read) and its person-only changes.
    private static func knowledgeArea(_ args: inout Arguments, json: Bool, base chosen: () async throws -> KnowledgeBase?,
                                      env: HarnessEnvironment, out: (String) -> Void) async throws -> Int32 {
        let title = args.value("--title"), description = args.value("--description")
        let add = args.values("--project"), remove = args.values("--remove-project")
        guard let name = args.positional() else {
            throw Failure(message: "Use: akit kb area AREA [--title T] [--description D] [--project P]… [--remove-project P]… [--json]")
        }
        try args.finish()
        let changes = title != nil || description != nil || !add.isEmpty || !remove.isEmpty
        let found: KnowledgeBase?
        if changes { found = try await writable(chosen) } else { found = try await chosen() }
        guard let base = found else { return noBase(json: json, out: out) }
        var settings: KnowledgeArea
        do {
            settings = try base.settings(area: name)
            if changes {
                if let title { settings.title = title }
                if let description { settings.description = description }
                settings.projects = settings.projects.filter { !remove.contains($0) } + add
                let path = try base.save(area: name, settings: settings)
                try await base.commit([path], message: "Edit the settings of area \(name)", env: env)
                settings = try base.settings(area: name)
            }
        } catch {
            throw Failure(message: error.message)
        }
        if json {
            out(encode(AreaAnswer(base: base.root.path, area: name, file: "areas/\(name)/\(KnowledgeArea.fileName)", settings: settings)))
        } else {
            let lines = ["area: \(name)", "title: \(settings.title ?? "-")", "description: \(settings.description ?? "-")",
                         "projects: " + (settings.projects.isEmpty ? "-" : settings.projects.joined(separator: ", "))]
            out(lines.joined(separator: "\n") + (changes ? "\nSaved areas/\(name)/\(KnowledgeArea.fileName), committed." : ""))
        }
        return 0
    }

    /// What the read commands print when this Mac has no base (exit 0).
    static func noBase(json: Bool, out: (String) -> Void) -> Int32 {
        out(json ? encode(NoBase()) : "No knowledge base on this Mac (a person creates one with akit kb init).")
        return 0
    }

    /// One arrow as `kb relations` and `kb neighbors` print it.
    private static func edgeLine(_ edge: MapGraph.Edge) -> String {
        "\(edge.from) → \(edge.to)" + (edge.kind.map { "  \"\($0)\"" } ?? "") + (edge.flow.map { "  flow \($0)" } ?? "") + "  (\(edge.map))"
    }

    struct PiTemplateAnswer: Encodable {
        let brain: String
        let layer: String
        let template: String
        /// "already set", "would write" or "written".
        let state: String
        let diff: String
    }

    struct AreasAnswer: Encodable {
        let base: String
        let areas: [KnowledgeBase.Area]
    }

    struct NotesAnswer: Encodable {
        let base: String
        let area: String?
        let notes: [KnowledgeBase.NoteEntry]

        private enum CodingKeys: String, CodingKey { case base, area, notes }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(base, forKey: .base)
            try container.encode(area, forKey: .area) // null for every area
            try container.encode(notes, forKey: .notes)
        }
    }

    struct MapsAnswer: Encodable {
        let base: String
        let area: String?
        let maps: [MapSummary]

        private enum CodingKeys: String, CodingKey { case base, area, maps }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(base, forKey: .base)
            try container.encode(area, forKey: .area) // null for every area
            try container.encode(maps, forKey: .maps)
        }
    }

    /// One map in `kb maps --json`: counts, the maps it jumps to, and an error for a file that
    /// can't be read.
    struct MapSummary: Encodable {
        let id: String
        let area: String
        let path: String
        let elements: Int
        let blocks: Int
        let arrows: Int
        let unbound: Int
        let jumps: [MapGraph.Jump]
        let error: String?

        init(_ map: MapGraph.Map) {
            (id, area, path, elements) = (map.id, map.area, map.path, map.elements)
            (blocks, arrows, unbound, jumps, error) = (map.blocks.count, map.edges.count, map.unbound.count, map.jumps, map.error)
        }
    }

    struct RelationsAnswer: Encodable {
        let base: String
        let note: String
        let relations: [MapGraph.Edge]
    }

    struct FocusAnswer: Encodable {
        let base: String
        /// The id `focus.json` keys the project by (its normalized remote, else `local/…`).
        let project: String
        let focus: String?
        /// override, area.yaml or repo; null without a focus.
        let source: String?

        private enum CodingKeys: String, CodingKey { case base, project, focus, source }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(base, forKey: .base)
            try container.encode(project, forKey: .project)
            try container.encode(focus, forKey: .focus)
            try container.encode(source, forKey: .source)
        }
    }

    struct PathAnswer: Encodable {
        let world: String
        let path: String
        /// `bases.json` sets the folder; false for the default one.
        let configured: Bool
        let isBase: Bool
        /// The Obsidian vault the folder is in (nearest folder with `.obsidian/`).
        let vault: String?
        let defaultPath: String
        /// The folder is in an Obsidian vault with Obsidian Sync on (`KnowledgeBase.syncWarning`).
        let warning: String?

        private enum CodingKeys: String, CodingKey { case world, path, configured, isBase, vault, defaultPath, warning }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(world, forKey: .world)
            try container.encode(path, forKey: .path)
            try container.encode(configured, forKey: .configured)
            try container.encode(isBase, forKey: .isBase)
            try container.encode(vault, forKey: .vault) // null outside a vault
            try container.encode(defaultPath, forKey: .defaultPath)
            try container.encode(warning, forKey: .warning) // null unless Obsidian Sync is on
        }
    }

    struct KindsAnswer: Encodable {
        let base: String
        let file: String
        /// The base has no kb.yaml, so these are the defaults.
        let defaults: Bool
        let kinds: [KnowledgeKinds.Kind]
    }

    struct SetAnswer: Encodable {
        let base: String
        let note: String
        let path: String
        let changed: Bool
        let properties: [String: KnowledgeNote.PropertyValue]
    }

    struct AreaAnswer: Encodable {
        let base: String
        let area: String
        let file: String
        let settings: KnowledgeArea

        private enum CodingKeys: String, CodingKey { case base, area, file }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(base, forKey: .base)
            try container.encode(area, forKey: .area)
            try container.encode(file, forKey: .file)
            try settings.encode(to: encoder)
        }
    }

    struct RenameAnswer: Encodable {
        let base: String
        let rename: KnowledgeRename
        /// false without --yes: nothing was written.
        let renamed: Bool
    }

    struct AddFolderAnswer: Encodable {
        let base: String
        /// The note's base-relative path: `areas/shop/shop-api.md`.
        let file: String
        let plan: KnowledgeFolderNote
        /// false without --yes: nothing was written.
        let written: Bool
        let kindAdded: Bool

        private enum CodingKeys: String, CodingKey { case base, note, file, folder, kind, repo, description, text, written, kindAdded }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(base, forKey: .base)
            try container.encode(plan.note, forKey: .note)
            try container.encode(file, forKey: .file)
            try container.encode(plan.path, forKey: .folder)
            try container.encode(plan.kind, forKey: .kind)
            try container.encode(plan.repo, forKey: .repo)
            try container.encode(plan.description, forKey: .description)
            try container.encode(plan.text, forKey: .text)
            try container.encode(written, forKey: .written)
            try container.encode(kindAdded, forKey: .kindAdded)
        }
    }

    struct RemoveAnswer: Encodable {
        let base: String
        let item: KnowledgeBase.Item
        /// false without --yes: nothing was removed.
        let removed: Bool

        private enum CodingKeys: String, CodingKey { case base, removed }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(base, forKey: .base)
            try item.encode(to: encoder)
            try container.encode(removed, forKey: .removed)
        }
    }

    struct SeedAnswer: Encodable {
        let base: String
        let world: String
        let seedVersion: Int
        /// created, updated or unchanged.
        let status: String
        let files: [String]
    }

    struct SeedRemoveAnswer: Encodable {
        let base: String
        let world: String?
        let removed: Bool

        private enum CodingKeys: String, CodingKey { case base, world, removed }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(base, forKey: .base)
            try container.encode(world, forKey: .world) // null for a base named by its path
            try container.encode(removed, forKey: .removed)
        }
    }

    /// P6: `{"base": null, "reason": "no base"}`.
    struct NoBase: Encodable {
        private enum CodingKeys: String, CodingKey { case base, reason }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encodeNil(forKey: .base)
            try container.encode("no base", forKey: .reason)
        }
    }
}
