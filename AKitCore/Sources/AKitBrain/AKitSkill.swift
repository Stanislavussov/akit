/// The `/akit` skill every new brain starts with: `skills/akit/SKILL.md`, manual in the
/// core layer, so agents can create layers and set up projects through the `akit` command.
enum AKitSkill {
    static let text = #"""
---
name: akit
description: Create or edit harness layers in the AKit brain (~/.akit/registry) and set up a project's harness from them with the akit command. Use when the user asks to make or change a layer, add skills or fields to one, or set up / re-render a project's AGENTS.md and skills, to make a skill Auto, Manual or Off in one project (akit skills mode), to set up the knowledge base (akit kb init, path, focus, accept, reject), and to read or run the weekly digest of GitLab and Azure DevOps (akit digest). Reading the knowledge base and the notebook is the akit-context skill.
---

# AKit: layers and project setup

The brain is a git repo at `~/.akit/registry` (no harness reads it):

```
skills/<name>/SKILL.md          skill library
layers/<name>/layer.yaml        a layer: fields, skills, files
layers/<name>/templates/        files rendered into a project
projects/<id>/answers.json      saved answers per project (written by akit, don't edit)
```

The `akit` command reads the brain and writes projects. Always go through it for projects;
edit brain files directly.

```sh
akit setup [--repo REPO] [--yes] [--skip-home]
                                # a new Mac: clone or create the brain, remember the projects
                                # folder, put core into ~, set up session capture
akit init                       # a new empty brain: core layer with /akit and /akit-context, git repo
akit machine                    # personal or work Mac
akit machine work [--name NAME] # project answers and locks stay on this Mac, never in the brain
akit machine personal           # back to committing them in the brain (the default)
akit config [--json]            # the brain folder, the project folders and the knowledge backup,
                                # the same for the app and the command (~/.akit/config.json)
akit config set brain DIR | project-roots DIR [DIR…] | backup on|off [--yes]
akit config reset brain|project-roots [--yes]
                                # change them as Settings does; without --yes only shown
akit check                      # problems in layers/skills (exit 1 if any)
akit layers [--json]            # what exists: fields, skills, files per layer
akit skills                     # skills in the brain
akit skills builtin [NAME…] [--mode auto|manual] [--json] [--yes]
                                # AKit's own skills (akit, akit-context) in an older brain:
                                # missing, outdated or not in core; --yes adds or updates them
                                # (one brain commit), then akit apply --home
akit import skills [NAME…|--all] [--from DIR] [--layer LAYER] [--mode auto|manual] [--json] [--yes]
                                # copy skills (from ~/.agents/skills by default) into the brain's
                                # skills/ and list them in a layer (core, manual by default); one
                                # commit. Without names it lists what it found and each one's state
akit layer new NAME [--description TEXT] [--requires LAYER[,LAYER…]] [--yes]
                                # an empty layer, committed
akit layer skill add LAYER SKILL… --mode auto|manual [--yes]
                                # list brain skills in a layer, committed; then apply where it renders
akit sync                       # pull other Macs' brain commits, push this one's
akit attention [--all] [--json] # what needs the user now, from every AKit screen: failed runs, reviews and
                                # sends, code reviews, reports and eval verdicts ready to read, MCP servers
                                # that don't connect, inbox proposals; each with an akit:// link that opens
                                # its place in AKit. Reads only; dismissing is on the Attention screen
akit skills state [NAME] [--json]  # each skill Claude Code or Pi sees, its switch in each harness
akit skills set NAME --harness claude|pi --state on|name-only|manual|off [--project PATH] [--yes]
                                # the harness's own switch, the skill's files stay: name-only lists
                                # only the name (Claude Code), manual = only /NAME runs it (Claude
                                # Code), Pi has on and off; shows the diff, --yes writes it
akit doctor [--json]            # when AKit doesn't behave, run this first: what it sees, what's wrong
                                # (--json: sections of lines, each ok or a problem)
akit doctor pi [--live] [--json] # when Pi misbehaves: install, settings, env, MCP, packages, skills, context
                                # (exit 1 on a problem); --live also connects MCP servers, checks sign-in;
                                # + lines: what recent Pi sessions say is extra, each with its akit command
akit instructions [FOLDER] [--harness claude|pi|codex|opencode] [--global] [--json]
                                # the instruction files each harness loads there, in the order the
                                # model gets them, with sizes and sections the model gets twice
akit instructions remove FILE (--line N | --section HEADING) [--yes]  # drop one section (a repeated one)
akit instructions global [--json]   # the global instructions: core's AGENTS.md text, its block in each global file
akit instructions global set FILE|- [--yes]  # new global text: diff; --yes commits it to the brain, writes the blocks
akit instructions seen [--days N] [--json]   # instruction files the recorded sessions really loaded: global + per project
akit instructions analyze [--part size|review|sessions] [--days N] [--agent claude-code|pi --model M] [--json]
                                # findings about the global text: size+repeats (no model), a model's review,
                                # rules broken / asked by hand in recorded sessions (model; send policy applies)
akit pi packages [install [SOURCE] | remove SOURCE] [--yes]  # Pi's packages; pi does the install
akit answers [PROJECT]          # saved answers of a project
akit plan  [PROJECT] [ANSWERS] [--json]  # every change with a diff; never writes
akit apply [PROJECT] [ANSWERS] [--include PATH]
# ANSWERS: --layers a,b  --set field=value (repeat)  --unset field  --targets claude,pi
#          --local-only yes|no|auto  (keep AKit's files out of git; auto: a work Mac yes)
akit worktrees [PROJECT] [--json]  # a local-only project's files: the links each git worktree lacks
akit worktrees sync [PROJECT]   # make the missing links (never removes anything)
akit move skill NAME --to PROJECT  # a global skill into the projects that use it (see below)
```

## layer.yaml

```yaml
name: take-home                 # same as the folder
description: Take-home assignment for a job application
requires: [base]                # rendered first, always selected with this one
conflicts: []
fields:                         # questions; never secrets
  - id: company                 # letters, digits, _ and -
    prompt: Company name
    type: text                  # text | bool | choice | multi
    required: true
  - id: stack
    type: choice
    options: [node, swift]
    default: node
skills:
  - name: grilling              # must exist in skills/
    mode: manual                # auto: agent sees and uses it; manual: only /name; off
  - tdd                         # bare name = auto
files:
  - template: agents.md         # in templates/
    to: AGENTS.md               # .md targets from several layers are glued in layer order
  - template: REVIEW.md
    when: stack == node         # field == v, field != v, or a bare field (set/true); list = all
```

Templates and skills use `\{{field}}`, `\{{project_name}}`, `\{{target}}` (`\\{{…}}` keeps the braces
as they are). Claude gets `CLAUDE.md`
(`@AGENTS.md`) and `.claude/skills -> ../.agents/skills` automatically. The same skill or
non-Markdown file from two layers needs `override: true` on the one that wins.

## Create a layer

1. `akit layers` and `akit skills` to see what exists; reuse layers through `requires`.
2. Ask what the layer is for, which skills (auto or manual), what the project's AGENTS.md
   should say, and which questions differ per project (those become fields).
3. `akit layer new <name> [--description …] [--requires core]`, show the user the preview, then
   `--yes` (one commit). Skills the same way: `akit layer skill add <name> SKILL… --mode
   auto|manual`; a skill that isn't in the brain yet: `akit import skills NAME… --layer <name>`.
4. Fields, templates and the AGENTS.md section have no command yet: write them in
   `layers/<name>/layer.yaml` and `templates/…`, keep AGENTS.md sections short, `akit check` until
   it reports no problems, show the user the files, then commit in the brain:
   `git -C ~/.akit/registry add layers/<name> && git -C ~/.akit/registry commit -m "Change layer <name>: …"`.

## Edit a layer

Skills go in with `akit layer skill add` (above). For the rest, read `layers/<name>/layer.yaml`
and its templates, change them, `akit check`, commit ("Change layer <name>: …"). Projects pick
the change up on their next `akit apply`.

## Bring a skill into the brain

A skill the user wrote that lives only in `~/.agents/skills` (or a project's folder) has no
history and is not laid out by AKit. `akit import skills` lists what it finds and each one's
state; `akit import skills NAME… [--layer L] [--mode auto|manual]` shows the copy and the layer
change; `--yes` after a yes. Skills installed from skills.sh or by another tool stay where they
are. Then `akit plan --home` (or the project's plan): the original folder shows as replaced, and
`akit apply --home --include PATH` (or `--include-unmanaged`) takes it over, with a backup.

## Set up or update a project

1. `akit answers <project>` (may be empty) and `akit layers --json`.
2. Read the project (README, task description) and ask only what's missing for the
   chosen layers' fields.
3. `akit plan <project> --layers … --set … --targets …` and show the user the result.
   ERROR/BLOCKED lines must be fixed first (a real `.claude/skills` folder has to move to
   `.agents/skills` or the brain).
4. Only after the user says yes: `akit apply` with the same arguments. Files AKit didn't
   write, or that were edited by hand, are skipped; pass `--include PATH` only when the
   user agrees to replace that file (there is a backup either way).
   AGENTS.md, CLAUDE.md and other layer templates are only a starting point: once the
   project edits one, it is the project's own, and a newer layer version shows as
   "LAYERS CHANGED" (taken only with `--include PATH`). Put project-specific rules
   straight into the project's AGENTS.md, not into a layer.
   Skills for one project: add them to the answers (`"skills": [{"name": "tdd",
   "mode": "auto"}]`; `"mode": "off"` drops a layer's skill here), or write a skill
   that lives only in the project in `.agents/skills/<name>/SKILL.md` (AKit never
   overwrites it).
5. Tell the user to review and commit the harness files in the project.

## Remove

Always run without `--yes` first and show the user what it says; add `--yes` after a yes.
Folders go to the Trash and each removal is one commit (then `akit sync`).

- A skill from a layer: `akit remove skill NAME --from LAYER`; re-apply the projects
  using that layer (`akit apply --home` for core).
- A skill from the brain: `akit remove skill NAME` (refused while a layer lists it).
- A skill from this whole Mac: `akit remove skill NAME --everywhere [--library]` lists every
  place a harness loads it from: own copies go to the Trash, layers and project answers that
  render it are committed and applied, other Macs' answers too. Copies git tracks, plugin,
  claude.ai and Pi package skills stay, with what to do. `--library` also deletes
  `skills/NAME` from the brain (git history keeps it).
- A layer: `akit remove layer NAME` (refused while other layers require it; it is dropped
  from saved project answers; re-apply those projects to take its files out).
- A project: `akit remove project [PROJECT|--home] [--keep-files]` trashes the files AKit
  wrote there (never hand-edited ones) and forgets the project in the brain.

## Home folder (core layer)

The core layer is rendered into `~` for every harness (`~/.agents/skills`, and
`~/.claude/skills` linked to it): `akit plan --home`, then after a yes
`akit apply --home` (`--include-unmanaged` to take over old copies AKit didn't write;
they are backed up). Run it after changing the core layer. The core layer's AGENTS.md
section goes into each harness's global instructions (`~/.claude/CLAUDE.md`, and the
file Pi reads in `~/.pi/agent`) as a block between `<!-- akit:core:start -->` and
`<!-- akit:core:end -->`; the text around it is the user's and stays.

The global instructions are that text: change them with `akit instructions global set FILE`
(show the diff, then `--yes` after the user agrees), never by editing `~/.claude/CLAUDE.md` or
Pi's AGENTS.md by hand. `akit instructions global --json` says, per global file, whether the
block is current, other tools' blocks (left alone) and the user's own sections not in the
brain yet (Brain → Global Instructions → Take Over… moves them). When the user asks whether
the global text is good, run `akit instructions analyze --json` first (no model); the
review and sessions parts send text to a model, so ask before running them. When AKit
doesn't find a global AGENTS.md the user says is there, run `akit instructions seen --json`:
it lists the files Claude Code and Pi sessions loaded, and `akitLooksHere: false` marks a
global file in another folder (a PI_CODING_AGENT_DIR only the shell sets).

## Sync between Macs

When the brain has a git remote (e.g. a private GitHub repo), run `akit sync` after
committing a change: it pulls the other Macs' commits (a conflict is undone and reported,
never forced) and pushes this Mac's. The app's Brain screen has the same Sync button. If
sync says the core layer changed, run `akit apply --home`. Uncommitted edits are never
synced; commit them first. On a personal Mac, sync first copies the text of the knowledge
bases and meetings (no audio, pictures or index) into the brain's `knowledge/<world>/` and
`meetings/` and commits it; never on a work Mac. Off: Settings → Brain repo → Back up
knowledge and meetings to the brain.

## Usage stats

`akit stats [--project ID|PATH | --all] [--days N] [--json]` reads the harness session logs
(imported into `~/.akit/index`): first-request context (recorded tokens) and which listed
skills take ≈ context space (tokens × requests) and how often the model or the user calls
them (`--details` for every skill). `--unused` keeps the skills with no call in the window;
`akit stats tools` does the same for tools and MCP servers. For a past period, use
`--from YYYY-MM-DD [--to YYYY-MM-DD]` instead of `--days` (whole days, `--to` default today;
calls after the last day don't count); it works with `akit stats`, `stats tools`,
`stats listing` and `stats loops`. `akit stats loops [--project X|--all] [--days N] [--json]`
lists stuck loops in Pi sessions: the user asked the same thing 3+ times in a row and the
agent answered almost the same, by model and thinking level, with the advice (at the 2nd
repeat raise thinking or switch the model). Use it when the user asks why the agent keeps
repeating itself or which model gets stuck. (`akit loop-check --harness pi` is the Pi
extension's live check; don't run it yourself.) `akit stats changes [--project X|--all] [--json]`
compares first-request context before and after each `akit apply` and each
`akit stats mark "<note>" [--at DATE]` (a change made by hand, e.g. a plugin disabled; mark
it when the user makes one). Sizes marked ≈ are estimates; never talk about money.

`akit stats listing [--project ID|PATH] [--days N] [--json]` compares Claude Code's skill
listing per session with its budget (skillListingBudgetFraction, default 1%): the share over
budget and the fraction that would keep every description. Use it when descriptions get cut.
`akit stats bindings [--days N] [--json]` shows how sessions are bound to projects (method,
confidence, unbound folders, suggested path templates for `~/.akit/insights.json`); use it when
a project's stats look empty.

Session capture: `akit sessions import [--json] [--quiet]` reads new Claude Code and Pi session
lines into `~/.akit/index` (counts, sizes and skill use, never message text); the stats commands
run it themselves. `akit insights install [--only claude|pi|launchd] [--dry-run]` shows every
write of the capture setup (the akit Claude plugin, a Pi extension, an hourly import); after a
yes, `--yes` does it. `akit insights status [--json]` shows the versions and the last import;
`akit insights uninstall [--yes]` removes them (files to the Trash). `akit insights publish
[--dry-run]` commits this Mac's usage summaries to the brain (a work Mac only brain skills'
counts under a pseudonym); `akit sync` does it too.

The capture setup also brings the decisions button: `/akit:decide` in Claude Code, `/decide`
and ⌥K in Pi send the agent the steps to save the session's decisions (`kb decide` in
`/akit-context`).

Session capture (`akit insights install`, also set up by `akit setup`) handles compactions
too: afterwards the latest summary is in `<repo>/.pi/plans/<session id>-compact/COMPACT.md`
(`~/.pi/plans/…` outside git) with the session log's path and where its summarized part
ends, and the agent gets a note naming them. Use the file and the log when the user asks
what a compaction dropped. (`akit compact-save` and `akit compact-note` are the hooks'
commands; don't run them yourself.)

## Corrections

`akit corrections [--days N] [--project X] [--json]` counts the sessions where the user
corrected the agent (interrupt, pushback, their own refusal of a tool call, bad rating), by
code. `akit corrections find [--show]` prints what Find Pattern would send (`--show` the text);
with `--yes` it makes one model call (Pi, GPT-6 Luna; `--model`, `--thinking`) and prints up to
3 patterns, each with the user's words verbatim and a rule. Use it when the user asks what they
keep correcting; ask before `--yes` (it sends session excerpts). `akit corrections apply ID
[--to global|PROJECT]` shows the diff of the rule under "## Rules from corrections"; after a
yes, `--yes` writes it (Global Instructions are committed and written home; a project's file is
never committed) and marks it. `akit corrections dismiss ID` hides a pattern. `akit corrections
rules [--json]` gives each rule's verdict after 10 sessions: fewer, no change or more
corrections; for no change or more, offer `akit corrections remove ID` (diff, then `--yes`).

## Agent reports

`akit reports [--days N | --from WHEN --to WHEN] [--harness pi|claude|all] [--json]` gathers the
sections Pi writes at the end of each task (Agent decisions, Autonomy improvements, Unknown
unknowns; `--section "NAME|ALIAS"` for others) from every session of a period, by section, with
time, project and session; `--markdown` as a document. It only reads. Use it when the user asks
what the agent decided, missed or would improve over some days. `akit reports summarize`
(same period flags, `--focus TEXT` for what to look at first, `--language`, `--model`,
`--thinking`) prints what would be sent; `--show` the text; ask before `--yes`: it sends the found
sections to a Pi model and saves a short report in ~/.akit/lab/agent-reports: up to 8 findings,
each with a severity (high, medium, low) and a prompt that fixes it (`--json` has them). `akit
reports list` and `akit reports show [FILE|latest]` read the saved ones; `show --prompts` prints
every prompt as one message; offer it when the user wants to act on the report.

## Recommendations

`akit recommend [--project ID|PATH | --all] [--details] [--json]` lists auto skills listed
in ≥ 20 sessions on ≥ 14 days that the model never called anywhere. Each entry has an id:

- `patch` (layer skill): `akit recommend apply ID` shows the layer.yaml change; after a yes,
  `--yes` commits it; then `akit plan`/`apply` the projects using the layer.
- `advice` (plugin, hand-installed, …): tell the user what it says; nothing to apply. A
  plugin (`skill` is `*`, its skills in `evidence.skills`) is enabled or disabled as a whole.
- `akit recommend dismiss ID [--yes]`: a layer skill gets `keep_auto: true` in layer.yaml
  (the rule skips it from then on); advice stays hidden until its ≈ context space doubles.

Show the user the recommendations and ask before `apply` or `dismiss` with `--yes`.

## Move a global skill into its projects

A global skill (core layer, or a folder in `~/.agents/skills`) that only one or two projects
use costs its description in every other session. `akit stats skill NAME [--days N] [--json]`
shows its calls per project (this Mac, unbound sessions, other Macs). Then:

```sh
akit move skill NAME --to PROJECT[,PROJECT…] [--mode auto|manual] [--local-only yes|no|auto] [--keep-global] [--keep-own]
```

It prints the plan: the brain import (library only), each project (its files, links into git
worktrees when local only), the core layer.yaml diff and the home folder's copies to the
Trash. Show it to the user; after a yes run it again with `--yes`. It stops before touching
core or the home folder when a project fails. Blocked lines: a project with its own copy
(`--keep-own` keeps it), a home copy edited by hand (bring the edits into `skills/NAME`
first), a claude.ai, plugin or Pi package skill (use `akit skills set` instead). For 3+
projects suggest a layer instead.

The reverse, when a project skill should be everywhere: `akit move skill NAME --to-global
[--from PROJECT[,PROJECT…]] [--mode auto|manual]` puts it into the core layer (committed),
applies the home folder, then takes it out of each project's answers with its Apply (default
`--from`: every project whose answers list it). The same preview first, then `--yes`.

## Port a Claude Code skill to Pi

When the user wants a Claude Code skill (an OMC or other plugin skill too) in Pi:

```sh
akit skills port SKILL [--to global|project PATH] [--model HARNESS[:MODEL]] [--no-model] [--json] [--yes]
akit skills port --check-only PATH [--json]
```

SKILL is a folder or a skill name Claude Code sees. It cuts the frontmatter to Pi's fields,
rewrites /plugin:x, .claude and .omc paths and tool names, copies OMC role prompts into
references/, then one model call (the translation model unless `--model`; `--no-model` skips
it) rewrites subagents, questions, task lists and MCP state, with one more call when leftovers
remain. It prints the check: pass, warnings (leftovers by file:line, lost numbers or headings)
or fail (exit 1). With `--to` it shows the SKILL.md diff; show it to the user, and after a yes
run again with `--yes` (the old folder goes to the Trash; a failed check is never written).
`--check-only PATH` checks an existing Pi skill folder. `--json` gives
{name, verdict, report, changes, files, skillMd, target, installed, answers, defaulted, rules}.

Before porting, ask the user the skill's questions: `akit skills port SKILL --questions --json`
gives [{id, family, question, options:[{id, title, rules}], recommended, evidence}]: the
alternatives catalog's (any family: test framework, package manager, HTTP client, …), the
Claude Code → Pi ones, and the model's for anything else (`--no-model`: without those). Ask
each one, then pass `--answer ID=OPTION`, or `--answer ID=other:TEXT` for an answer in the
user's words; an unanswered one takes its recommended option and shows as "(default)". A
change of the user's own: `--change "replace axios with fetch"` (the model writes its rules
and checks). Rules directly: `--rules PRESET|FILE` (`akit skills port presets` lists them, each
catalog pair is one, e.g. npm-to-pnpm; `presets save NAME FILE` saves one), or `--rule 'FROM => TO'`,
`--rule 're:PATTERN => TO'`, `--forbid TOKEN`, `--note TEXT` (all repeatable). Their
leftovers show as `[your …]` hits. `--check-only PATH --rules …` checks a port against them.

## Skill modes per project (Pi)

When the user wants a skill Auto, Manual or Off in one project only (not everywhere), set its
mode for the project; no file goes into the repository, and every checkout and git worktree
of the project (same `origin`) shares it. Pi applies it through AKit's extension, from its
next run.

```sh
akit skills mode [--project PATH] [--json]          # skills Pi loads here: name, mode, from (project
                                                    # entry or SKILL.md), source (yours/project/package);
                                                    # my-NAME = your NAME that the project's NAME hides
akit skills mode NAME auto|manual|off [--project PATH] [--yes] [--json]
                                                    # set it for the project of the cwd (or PATH)
akit skills mode NAME --reset [--yes]               # take the entry out: its SKILL.md decides again
akit skills mode --reset-project [--yes]            # take every entry of the project out
akit skills mode NAME auto|manual --global [--yes]  # the skill everywhere: its SKILL.md (Model invocation)
akit skills extension install|status|uninstall [--yes] [--json]
                                                    # the Pi extension that applies the modes
```

Auto: listed to the model. Manual: only `/skill:NAME` runs it. Off: not listed and
`/skill:NAME` is refused (not a lock: the model can still read the file). Without `--yes` each
write is a preview: show it to the user, then run it again with `--yes` (a backup goes to
`~/.akit/backups`). A write says when the extension is missing; then offer
`akit skills extension install` (preview, then `--yes`). `--global off` is refused: Off
everywhere is `akit skills set NAME --harness pi --state off`. The modes live in
`~/.akit/local/skill-modes.json` (one file per Mac); `akit skills resolve` is the
extension's, not for you.

## MCP servers

When an MCP server doesn't work in Claude Code or Pi, ask the harness itself:

```
akit mcp check [NAME] [--harness claude|pi] [--project PATH]
```

It runs `claude mcp get NAME` / `claude mcp list` or `pi mcp list --json` in the server's
project (a global server in `--project` or the home folder), with the login shell's
environment. One line per server: Connected, Failed (with the harness's error), Missing
Variables (named), Needs Sign-In, Pending Approval, Untrusted Project, Off, Timed Out,
Not Found; Pi also counts the tools. Exit 1 when a checked server doesn't connect (Off is
fine). It starts the servers (npx, docker), so run it when asked, not in a loop.

- Missing Variables: the user stores the value (MCP Servers → Set Variable… in the app);
  never ask for or print the token.
- Needs Sign-In: `akit mcp login NAME --harness claude|pi [--project PATH]` shows what it
  runs; after a yes, `--yes` starts the harness's own sign-in (a browser; the harness keeps
  the credentials, akit never reads them).
- Pending Approval (a project's `.mcp.json` server in Claude Code):
  `akit mcp approve NAME --project PATH` shows the one key it adds
  (`enabledMcpjsonServers` of `.claude/settings.local.json`); after a yes, `--yes` writes it
  with a backup. Never show or read the rest of that file.
- Off without deleting: `akit mcp state [NAME] [--json]`, `akit mcp set NAME --harness claude|pi
  --off everywhere | --off project --project PATH | --on` (shows the change; `--yes` writes).
  `--on` removes only what AKit added; `--on --include-unmanaged` also removes entries made by
  `/mcp` or by hand. `--json` gives each server's switches, Pi's exposure, the variables it
  needs (names only, and whether AKit's Keychain has each) and its last check.
- All claude.ai connectors in Claude Code: `akit mcp connectors on|off` (shows the change;
  `--yes` writes `disableClaudeAiConnectors` in `~/.claude/settings.json`).
- Pi's tools cost too much context: `akit mcp set NAME --harness pi --exposure deferred`
  (also `direct`, `codemode` = Pi's default, `hidden`; shows the change; `--yes` writes).
  `akit doctor pi` suggests it for a direct server Pi rarely calls.

## Flows (multi-step runs for Pi)

A flow is a column of Pi steps (each with the user's whole Pi setup: extensions, MCP, skills;
agent, model, skills, built-in tools, routes on done/failed/blocked,
gate, max rounds); a read-only step may run on Claude Code instead (`harness: claude-code`, its
answer is the handoff; it has no skills of its own, only its step's, from Pi's or Claude Code's
skill folders, plus the project's AGENTS.md; its bash only reads; the check refuses it unless the
sending policy allows Claude Code for code worked on with Pi). Pi runs it with `/flow [name] <task>`; akit reads and checks the files Pi runs
(the project's `.pi/flows/*.yaml`, then `~/.pi/agent/flows/`) and edits the brain's flows.
There is no `akit flow run`. `akit flow --help` lists every flow command with its `--json` shape.

- `akit flow list [--project PATH] [--json]`: the flows and their steps, or why a file can't be read.
- `akit flow show NAME [--json]`: a flow's steps, models, skills, tools and routes.
- `akit flow check [NAME] [--json]`: run before Apply or when the user asks why a flow fails;
  exit 1 on an error (unknown or malformed route, a failed/blocked route to a later step, step
  tools outside the flow's, unsafe check commands, missing skills, the reviewer on the
  implementer's model, a Pi feature this Mac lacks). Fix it with the edit commands below or the
  Flows screen, not by hand.
- `akit flow runs [--project PATH] [--json]`: the project's runs (`.pi/akit-flow/runs`), newest
  first: status, each step attempt's state, time, tokens, deviations (with the quote), evidence,
  session file, and a step the routes forbid (`forbiddenNext`). Use it when the user asks how a
  run went or why it stopped. Read only; stopping a run is the Runs screen's Stop… (it writes
  `STOP`; `/flow resume` in Pi goes on).
- `akit flow schema`: the JSON Schema of a flow file.
- `akit flow export NAME [--out FILE] [--project PATH]`: the review pack (the Flows screen's
  Export): each step's settings, routes, child command, instructions, first-round prompt and
  skill texts, the flow file and the runner's prompt code, secrets masked. Use it when the user
  wants a flow reviewed by an agent with a fresh context.
- Edit a brain flow (`brain/flows/NAME.yaml`), e.g. to apply such a review: without `--yes` each
  shows the YAML diff and the check; `--yes` writes and commits; a change that adds a check error
  is refused (exit 1). `--json`: {name, path, written, diff, issues}.
  - `akit flow set NAME STEP FIELD VALUE [--file FILE|-]`: agent, model, harness (pi,
    claude-code), thinking (default, off … max), prompt (the step's instructions; `--file -` reads
    stdin), skills, tools, paths, extensions (comma lists, `none` clears), checks (`;` list), bash,
    gate (yes/no), max-rounds (1-9).
  - `akit flow set-flow NAME tools|minPi VALUE`; `akit flow route NAME STEP KEY TARGET` (KEY
    `failed`, `blocked:disputed` …; TARGET a step, `end`, or `stop` to drop the route);
    `akit flow add-step NAME AGENT --model M [--id ID] [--after STEP]`; `akit flow remove-step NAME
    STEP` (drops the routes to it); `akit flow move-step NAME STEP --after STEP|--first`.
  Show the user the diffs before `--yes`, write instructions in English, and say that Pi gets
  the change after Apply.
- `akit doctor` probes this Mac's Pi (`pi --version`, `pi --help`; no secrets) into
  `~/.akit/local/pi-capabilities.json`, which `akit flow check` and the Flows screen read; it also
  says whether each project with flows keeps `/.pi/akit-flow` out of git and names run worktrees
  over 14 days old that were kept for uncommitted changes.

Flows are made in AKit's Flows screen (Setup → Flows): New from Template → Feature or an
OMC-like preset (autopilot, ralplan, ralph, deep-interview, tdd, debug, review, interrogate, …), the step
cards by clicks, Check, Save (writes `brain/flows/<name>.yaml` and commits), Layers (adds the flow
to a layer's `flows:`). Apply (`akit plan` / `akit apply`, or Apply… on the screen) renders a
layer's flows to `.pi/flows/<name>.yaml` (home layer: `~/.pi/agent/flows/`) and the runner to
`.pi/extensions/akit-flow/`, with a backup and a diff; a flow or runner file edited by hand is
shown with its diff and left alone, so undo the edit or delete the file, then apply again.

Runs are watched in AKit's Activity → Runs: each step's state, time, tokens, deviations,
handoff and check evidence; a step opens in Lab (Open in Lab…), Corrections, or Sessions (the
Flow Steps filter; step sessions stay out of Insights). Run worktrees
(`~/.akit/local/flows/runs/<run>/worktree`) unused for 14 days are removed when the run's lock is
dead and the worktree is clean; a dirty one is kept and flagged there.

## Lab: session reviews, replays and error analysis

Lab runs measure agent sessions; files in `~/.akit/lab`. Every run that sends session data or
code to a model goes through the sending policy (`akit lab policy`), the scrub and the monthly
limit, and shows what it sends first. `akit lab --help` lists every option.

```sh
akit lab analyze SESSION [--json]      # one session's numbers: calls, fresh tokens, context rent,
                                       # tool errors, re-reads, interrupts, commits. No model call
akit lab new review SESSION [--harness claude-code|pi] [--model M] [--language LANG] [--no-start]
                                       # a model reads the session: one paragraph, up to 3 improvements
akit lab new replay COMMIT [--repo DIR] [--setups full,lean] [--repeats N] [--no-start]
                                       # redo a commit from its parent in an isolated clone; its tests judge
akit lab new analysis [--project ID|DIR] [--size N] [--yes]
                                       # error analysis over N sessions: shows the sample, reviewer
                                       # and ≈ cost; --yes queues it
akit lab task COMMIT [--repo DIR]      # check a commit as a task: its tests on the parent and the commit
akit lab compare COMMIT [--json]       # a commit's replays per setup: passed, tokens, calls, time
akit lab list [--json]                 # runs, newest first
akit lab show ID [--json]              # one run: state, metrics, test results, review
akit lab start                        # start the next queued run, if none is running
akit lab cancel ID                     # stop a running run, or drop a queued one
akit lab remove ID                     # move a run's folder to the Trash
akit lab sends [--json]                # the send log: what went where, tokens, recorded cost
akit lab settings [--json]             # the review language (Settings → Lab)
akit lab settings language LANG [--yes]
                                       # the language of reviews and analyses without --language
akit lab policy scrub                  # what is masked before a send: host names, other patterns, e-mails
akit lab policy scrub host|pattern add REGEX [--yes]
akit lab policy scrub emails mask [--yes]
                                       # mask more before a send; only widens the protection
```

Removing a scrub pattern or keeping e-mails is for the user, in Settings → Sending policy: the
command has no way to do it. Ask before `akit lab new … --yes` or a run without `--no-start`: it spends
tokens. `akit lab run ID` is what the
run's tab executes; don't run it yourself.

Error analysis (`akit analysis --help` for every option; files in `~/.akit/lab/analysis`) finds
failure, success and efficiency modes across many sessions:

- Notes and signals: `akit analysis notes [SESSION] [--json]`, `akit analysis signals [--json]`
  (cheap signals, no model), `akit analysis check [MODE…] [--json]` (the modes' code checks).
- Modes: `akit analysis modes [--all] [--json]`; `akit analysis mode show|rename|edit|merge|split|
  reject|restore|confirm|scope|exemplar|history ID …` (each change is a commit in the modes
  repository; split keeps the old mode's kind).
- The model side (sends notes; cost first, then `--yes`): `akit analysis route SESSION`,
  `akit analysis cluster`, `akit analysis retro MODE`; batches: `akit analysis batch
  list|show|pause|resume`.
- The user's side: `akit analysis queue [--json]` (what waits for the user), `akit analysis
  accept|reject|spot|unclear SESSION#NOTE`, `akit analysis bootstrap …` (the user's own labels
  before the model's), `akit analysis tough MODE SESSION present|absent`. These are the user's
  judgments: run them with the user's answer, never on your own.
- Reports and checks: `akit analysis report [BATCH] [--compare BATCH] [--json]`, `akit analysis
  judge enable|disable|run MODE`, `akit analysis validate MODE dev|test`, `akit analysis
  validation [MODE] [--json]`.
- Fixes (AKit never applies them): `akit analysis fix draft|applied|show|status MODE …`.
- Controlled evals (did a fix help on fixed tasks?): `akit analysis control tasks|task|run|
  compare|evaluate|layer-sets|layer-set …`.

## Translate

`akit translate --to LANG FILE|- --origin code|claude|pi:PROVIDER|merge-request [--json]`
translates model-written output with the translation model; the original never changes.
`--notes SESSION`, `--lab-run ID` and `--review RUN` translate a reviewed session's notes, a Lab
review or an AKit Review run (kept next to them, so asking again costs nothing). `--origin` says
where the text came from, for the sending policy. `akit translate model [HARNESS [MODEL
[EFFORT]]]` shows or sets the model (Settings → Translation model). `akit translate --help`
lists the languages.

## Merge request review

`akit review post RUN [--yes] [--publish] [--json]` prints a run's requests; with `--yes` it sends
the approved ones as draft notes through Pi's GitLab MCP server, word for word (the user
publishes them in GitLab with Submit review). A GitLab MCP server without draft notes (GitLab's
own) can only publish at once: those requests come back as needing `--publish`, and
`--yes --publish` publishes them right away, which everyone on the merge request sees. Ask the
user before `--yes`, and again before `--publish`; `--json` gives {sent, published, needsPublish,
failed}. The Review screen has Send Drafts… and Publish Now….

`akit review map RUN [--json | --mermaid]` prints a review run's change map: the changed files
by module with their lines and worst finding, the unchanged files that import them, the
boundaries the change provides or uses (APIs, packages, events, infra, config) and the other
repositories that use them. Use it when the user asks what a merge request affects; `--json`
for the data, `--mermaid` for a `flowchart LR` to paste. It never posts anything.

`akit review MR-URL --impact auto|off|always` (also `akit review local`) says whether the review
looks for uses of the change in other GitLab repositories through the GitLab MCP server: `auto`
(default) when the brief found a boundary, `always`, or `off`. The kept uses are on the map and
in `context/consumers.md`; a use the change breaks becomes a `contracts` finding on the changed
line. Use `--impact off` for a quick review, `always` when the user asks what else a change breaks.

`akit review overview RUN [--json | --mermaid]` prints a review run's overview: 3–5 points on what
happens, the modules that change with their files and why (from the work item chain, the
description and the notes), where the why comes from, and the flow as Mermaid with the changed
parts marked and the other repositories added. Use it when the user asks what a merge request
does or why; `--json` for the data, `--mermaid` for the flow only. It is never posted.
`akit review MR-URL --summary-language CODE` (also `akit review local`; `summary_language` in
review.yaml or a profile's `review:`) sets the overview's language (`en`, `ru`, `cs`, …); the default
is the Mac's preferred language, else English. GitLab text keeps `posting: language`.
`akit review MR-URL --verifier-thinking LEVEL` (also `akit review local`; `thinking: verifier:` in
review.yaml) sets how hard the verifier model thinks: off, minimal, low, medium,
high, xhigh or max; alone it keeps the configured verifier model. The New Review sheet has the
same menu (Verifier thinking).
`akit review local [PATH] --harness claude-code` runs the passes on Claude Code instead of Pi (the
user's Claude subscription): Read, Grep and Glob over the run's copy and context pack only, no MCP
server, so no `--link`, `--extra-server`, `--pi-flags` or `--step`; a merge request always runs on
Pi. Its models are review.yaml's `claude: { models: {passes, verifier}, thinking: {…} }` (default
sonnet and opus, effort high; `models:` and `thinking:` stay Pi's); `--passes-model`,
`--verifier-model` and `--verifier-thinking` (low…max) choose them for one run. `harness:` in
review.yaml or a profile's `review:` makes it the default for local reviews. On a work Mac the
sending policy needs Claude Code on the allowed list; `akit lab policy allow claude-code anthropic
EMAIL ORG --local-review-only` allows it for these reviews only. Discuss in Pi, Ask, Why Missed?
and Debug's analysis stay Pi-only. In the app: New Review… → Local Workspace → Harness, and
Review Settings… → Harness (Save Claude Code Settings…). `--github` (or `claude: { github: true }`)
lets these passes read public code on GitHub with WebFetch, allowed for github.com,
api.github.com and raw.githubusercontent.com only (any other host is denied); `--no-github` turns
it off for one run. Use it when the notes ask to compare the change with a known library.
`akit review kb-gaps RUN [--json]` lists what a review missed in the knowledge base: searches
with no answer, gaps a pass reported with `system: knowledge`, and notes it used without a
`description:`; each line ends with the `akit kb propose …` command that fills it. Use it after a
review when the user asks what the base lacks; propose notes only with the user's words, never
invent facts. Every note needs `description:` (one line: agents read it first and open the note
only when needed; `akit kb lint` reports `missing-description`), so pass `--set description=…`
when you propose a note. The Review screen has the same list (Missing in the knowledge base,
Propose Note… / Propose Description…).
`akit review ask RUN [--finding ID] (--question TEXT | --note TEXT) [--json]` asks Pi about a
finding (or the whole review without --finding) or adds the user's knowledge; Pi forks the
conversation's last session, so it remembers the review and the earlier questions. A note may
change the findings: AKit makes a new version and plans the requests again (nothing is sent).
Use it when the user wants an answer about a finding or tells you something the review should
take into account; `--json` gives {id, finding, kind, text, answer, error, version, changes}. The
Review screen has Ask… and Add Note… on each comment and an Ask… menu for the whole review.
`akit review log RUN --full [--no-cut]` prints everything to debug a run, masked: the prompts, each
pass's transcript (tool calls with arguments, results, the model's text and thinking), every MCP
call with its arguments and answer, findings, plan and send log; long items lose their middle
unless `--no-cut`. It holds work data: show it to the user, never paste it anywhere else.
`akit review debug RUN [--checks] [--json]` finds gaps in the review process (not in the code):
AKit's checks without a model (failed passes, no diff, failed or blocked MCP calls, answers Pi
cut, roles that read nothing, findings the verifier mostly rejected), then Pi with the run's
verifier model reads the full log and says what went wrong and what to change; `--checks` skips
the model. Use it when the user asks why a review missed something, failed or found too little.
The report is saved in `<run>/debug/`. In the app: Review → a run → Debug… (next to Log…), and
Copy Full Log in Log….
`akit review why-missed RUN MISSED [--question TEXT] [--json]` asks why the review missed an item
the user added with `akit review missed` (ids m1, m2, … in `akit review show RUN`): AKit traces it
through the run (in the change? which roles read the file, what they found near it and what became
of it), then Pi with the run's verifier model, reading only, names the cause and one to three
changes (a role rule ready to paste first). Again with `--question`: a follow-up in the same
thread. Use it when the user asks why a review didn't find a specific thing; `--json` gives {id,
missed, question, answer, error, model, credits}. Nothing changes, nothing is sent. In the app:
Why Missed? under Missed by the reviewer, with a follow-up chat; Add and Ask Why in Add Missed….

`akit review points [PATH] --find TEXT [--kind branches|tags|commits] [--json]` lists the branches, remote branches, tags and
commits of a local workspace whose name, commit message, author or id start holds every word of
TEXT (refs first, the most recent first; `--kind` keeps one kind). Use it when the user names a branch or a commit only
roughly, then review with `akit review local [PATH] --base NAME --head NAME`: `--head` ends the
range at another branch or commit than HEAD (without the uncommitted changes), e.g.
`--base v1.4.0 --head v1.5.0` for what a release added. In the app: New Review… → Local
Workspace → Find… next to Base and Head.

Working with a run's requests (the Review screen does the same):

```sh
akit review runs                       # every run on this Mac, newest first
akit review show RUN                   # passes, requests with their decisions, what stays in AKit
akit review approve RUN REQ… [--text FILE]  # approve requests (r1 r2 …); --text replaces one's text
akit review reject RUN REQ --reason TAG [--comment TEXT]
                                       # TAG: false-positive, no-context, style-nit, wrong-anchor,
                                       # already-handled, wrong-requirement, out-of-scope
akit review inline RUN FINDING         # an "only in AKit" finding becomes a request
akit review missed RUN TEXT [--file F --line N]  # what the reviewer missed; stays in AKit
akit review passes RUN [--anyway]      # run the passes again on a gathered run
akit review discuss RUN                # write the Discuss in Pi… script and print how to start it
akit review apply RUN                  # a new version of the findings from what Pi submitted there
akit review check [--project P] [--extra-server NAME]…
                                       # Pi's MCP servers and what review may do with each tool
akit review pi                         # Pi subagents, prompt templates and skills a step can run
akit review eval [list] | eval add RUN [--clean] [--finding ID]… | eval remove ID
                                       # the eval set: merge requests with the findings a good review reports
akit review outcomes [RUN] [--sync]    # what became of the posted threads, accepted share by role and model
akit review quality                    # precision by role, scenario and model from your verdicts
```

Approvals and rejections are the user's verdicts (`akit review quality` learns from them): run
them when the user gives them.

### Review roles and configuration

When the user wants a new review role (what a reviewer checks: translations, accessibility, their
team's rules…), a scenario (which roles run) or a change to the review's configuration, write it with
these commands: they check the text. Each prints the diff and writes nothing; show the
diff to the user and run it again with `--yes` after a yes. Delete a role or a scenario only when
the user asks for that one by name, and show the list `delete` prints (it may take roles with it)
before `--yes`. To build a scenario for a problem the user describes, `scenario write` with their
words; link the skills that hold the rules with `link`. A new role runs in no scenario until
`scenario add-role` puts it there.

```
akit review roles [--project P] [--json]          # roles with their source (built-in, global, project)
akit review scenarios [--project P] [--json]
akit review role show ID [--project P]            # the SKILL.md text the level sees
akit review role new ID [--project P] [--file PATH|-] [--yes]
                                                  # from the template, or your text (- = stdin)
akit review role save ID --file PATH|- [--project P] [--yes]
akit review role duplicate ID --project P [--yes] # the global role as the project's own copy
akit review role reset ID --project P [--yes]     # the project's copy to the Trash
akit review role write ID --describe TEXT|--describe-file PATH|- [--skill NAME|PATH] [--model M] [--thinking T] [--project P] [--yes]
                                                  # Pi drafts the role from the user's words
akit review role skills [--json]                  # the skills that can write a role or be linked
akit review role link|unlink ID SKILL… [--project P] [--yes]
                                                  # skills: the role's passes load too (by name)
akit review role delete ID [--project P] [--yes]  # to the Trash with the projects' copies; id to removed:
akit review scenario show|new|save|duplicate|reset|write|skills|link|unlink ID …   # the same for scenarios
akit review scenario delete ID [--keep-roles] [--project P] [--yes]
                                                  # also the roles only it uses, unless --keep-roles
akit review scenario add-role ID ROLE [--optional] [--project P] [--yes]
                                                  # a role into a scenario (required unless --optional)
akit review scenario remove-role ID ROLE [--project P] [--yes]
akit review scenario move-role ID ROLE --up|--down [--project P] [--yes]   # roles run in the listed order
akit review defaults show | save --file PATH|- [--yes]    # ~/.akit/local/review/review.yaml
akit review profile show SLUG | new SLUG [--yes] | save SLUG --file PATH|- [--yes]
```

Without `--project` a role or scenario is global (every project on this Mac): a role is the skill
`~/.agents/skills/review-<id>/SKILL.md`, Manual (`disable-model-invocation: true`, so the harnesses
that read that folder don't list it in every request; the review passes still get it), a scenario
is `~/.akit/local/review/scenarios/<id>.yaml`. With `--project P` it is that project's own copy,
only on this Mac (`~/.akit/local/review/projects/P/`): use it for anything that names work
systems, hosts or people. The profile P must exist: `akit review profile new P` writes a
template; fill in its `gitlab:` before a review uses it.

The worktree: with `checkout: PATH` it comes from the user's clone; without it AKit clones the
project itself into `~/.akit/local/review/repos/<host>/<path>` (SSH, then HTTPS; `clone_url:`
overrides, `clone: false` turns it off) and fetches before each run; the run's worktree is on
a branch `akit-review/<run>`, and deleting the run removes both. A run unused for 14 days
loses its worktree and branch (the app checks at launch and every 6 hours; `akit review prune
[--days N] [--json]` lists them, `--yes` removes them); findings and requests stay. The passes,
`ask` and `discuss` make it again on their own, `akit review restore RUN` (Restore Files) at
once: fetch, worktree at the same commit, setup commands. With the clone git gives the
diff, the merge base and the earlier merge requests, so the fetch pass reads less through
GitLab's MCP server. `setup:` in the profile (a list of command lines, e.g. `- npm ci`; Review
Settings… → Setup commands) runs in every run's worktree before the passes; `--setup COMMAND`
(repeatable; New Review… → Setup commands for this run) adds commands for one run. They run
the merge request's own code; a failed one stops the rest and becomes a `setup` gap
(`context/setup.md`, full logs in `<run>/setup/`).

A role is one SKILL.md. Write `name: review-<id>` (a-z, 0-9, -), a one-line `description:`, and an
`akit-review:` block, then the checklist as a list the model can follow:

```
---
name: review-i18n
description: "Review a change for text users see that is not translated or formatted for their locale"
disable-model-invocation: true  # global roles are Manual
akit-review:
  min_severity: low             # nit, low, medium, high, critical
  max_findings: 6               # 1–20
  needs: [diff, full_files]     # also wi, history, tests
  do_not_comment:
    - style, and naming taste
---

- New UI strings written in code instead of the translation files.
- …
```

When the user describes a role and wants Pi (with a writing skill) to write it, or asks for
"Write with AI", use `akit review role write ID --describe "<the user's words>"`: Pi drafts it with
`--skill` (default `review-role-writer`, AKit's own guide; `role skills` lists the skills of
`~/.agents/skills`, or give a skill folder or its SKILL.md), the review's passes model unless `--model`, with no
tools and no MCP. AKit checks the draft is a role and prints the diff; `--yes` saves it. It costs
credits; pass the user's words as they gave them. When you write the role yourself, use
`role new ID --file -` instead.

A new role runs only when a scenario names it (`roles: { required: [...], optional: [...] }`),
when a profile adds it (`roles: { add: [...] }`), or for one run with `akit review MR-URL --role +ID`.
Check the result with `akit review config show [--project P] [--scenario S]`. In the app,
Review → Roles / Scenarios only show them.

`akit review MR-URL MR-URL… [flags]` reviews several linked merge requests (a frontend and its
API in other repositories) as one change: the roles read every diff and check that the sides still
fit, the first sets the profile, scenario and roles, each finding goes to drafts in its own merge
request, and files of the others are named `@<project>/<path>`. `MR-URL@COMMIT` reports only on
lines changed after that commit of the merge request; without it the review starts at the merge
base. Use it when the user's change spans repositories, or asks to look only at the last commits.
In the app: New Review… → Merge requests, one address per line, a commit after an address.

## Weekly digest (GitLab and Azure DevOps)

What happened in the user's GitLab project and Azure DevOps (work items and wiki): Pi reads them
through the user's MCP servers (reading tools only), AKit builds every list, a model writes only
short lines of meaning. Use it when the user asks what moved in their projects, what the team or
one person did, or what changed in the wiki.

```
akit digest show last [--json | --log]             # the latest digest as Markdown; read it first:
                                                   # it may already answer the question (free)
akit digest list [--json]                          # past digests: id, state, period, credits
akit digest run [--period since-last|last-week|last-sprint|current-sprint|last-month]
                [--from YYYY-MM-DD --to YYYY-MM-DD] [--source NAME]… [--cap N] [--language CODE]
                [--collect-model M] [--collect-thinking T] [--meaning-model M] [--meaning-thinking T]
                [--yes] [--json]                   # without --yes: the plan and the last run's
                                                   # credits, nothing runs
akit digest person NAME [--period …] [--yes] [--json]   # one person's work (username, name or e-mail)
akit digest settings [--json]                      # sources, starred people, models, cap, reminder
akit digest check [--json]                         # which Pi MCP servers and reading tools each
                                                   # source would use; no model
akit digest reminder install|remove|status         # the weekly launchd reminder (it only asks)
```

A run costs credits (1 credit = 1,000 tokens; the cap stops Pi). Show the plan (the command
without `--yes`) and ask the user before you add `--yes`. Sources and the reminder are set in
the app (Digest → Digest Settings…) or `~/.akit/local/digest/settings.json`. A digest names
colleagues and their work: it stays in `~/.akit/local/digest`; never copy it into the brain or
a commit.

## Knowledge base

Notes and maps of the systems around a repository: which service sends what to whom, which
repo owns what. A base is a folder per world (by default `~/.akit/local/knowledge/<world>`, or
the folder `akit kb path` sets, like one in an Obsidian vault; git without a remote);
`areas/<area>/` holds the notes, one area per project, system or unrelated entity.
Reading the base, proposing to it and the notebook (`akit notebook`) are in the
`/akit-context` skill; this part is about setting the base up.

A review (`akit review MR-URL` or `akit review local …`) reads a base only as a card,
`context/knowledge-card.md`: the systems the change touches (a note's `files:`), the rest of
the repository's areas, their relations and neighbours, within a token budget. The project
profile sets it (`knowledge_base: WORLD|PATH`, `knowledge_budget: N`, default 8000; Review
Settings… → Knowledge base); for one run add `--knowledge-base WORLD|PATH` and
`--knowledge-budget N` (`--gather-only` stops before the model passes).

Commands marked "for a person only" in `akit kb --help` change the base: run them only when
the user asked for that action in this session; otherwise propose (`akit kb propose`) or ask.
Never accept or reject a proposal on your own: the user decides. They commit at once, one
commit per command:

```
akit kb init [--world NAME]                        # create a base
akit kb new-note AREA NAME [--group G] [--kind K]  # a new note (--group: in the folder G of the area)
akit kb new-map AREA NAME                          # a new, empty map areas/AREA/maps/NAME.excalidraw
akit kb edit NOTE (--file F | --stdin) [--set KEY=VALUE]… [--yes] [--json]
                                                   # change an existing note at once, no proposal:
                                                   # ## Heading blocks or the whole note, as propose
                                                   # takes them; without --yes it shows the diff,
                                                   # --yes backs the note up, writes and commits it.
                                                   # Only when the user asked you to edit the note;
                                                   # otherwise propose. --json: {base, note, path,
                                                   # changed, written, backup, diff}
akit kb set NOTE KEY=VALUE… [--unset KEY]… [--json]
                                                   # note properties (kind=flow, owner=team-a,
                                                   # files=[a.ts, b.ts]); one frontmatter line each;
                                                   # status=done moves a task note's card on its board
akit kb kinds add NAME [--fields a,b] | fields NAME a,b | remove NAME | rename OLD NEW [--json]
                                                   # rename rewrites kind: in every note, all or nothing
akit kb area AREA [--title T] [--description D] [--project P]… [--remove-project P]… [--json]
akit kb path [WORLD] [--set PATH | --move PATH | --reset] [--json]
                                                   # where the world's base lives (this Mac only):
                                                   # --set uses a folder (an Obsidian vault too),
                                                   # --move commits pending edits and moves it,
                                                   # --reset goes back to ~/.akit/local/knowledge
akit kb focus [FOLDER] --set AREA | --clear [--json]
                                                   # the area a project starts from, kept on this
                                                   # Mac (~/.akit/local/knowledge/focus.json);
                                                   # --clear goes back to area.yaml and repo:
akit kb rename NOTE|MAP NEW [--yes] [--json]      # rename a note or map and every link to it,
                                                   # all or nothing, one commit; without --yes it
                                                   # only shows the plan (refused with its diff when
                                                   # another link would change its target)
akit kb accept ID [--yes] [--json]                 # accept a proposal: shows the diff; --yes backs
                                                   # the note up, writes it and commits it with the
                                                   # proposal's removal; an arrow or a map: exit 2,
                                                   # accepted in the app
akit kb reject ID [--yes] [--json]                 # a proposal to the Trash
akit kb check-model [MODEL [THINKING]] [--harness pi|claude-code]
                                                   # the check model of kb check: harness (default
                                                   # pi; each keeps its own model) and a model from
                                                   # that harness's list only (no MODEL: shows the
                                                   # list); default the GPT-6 Luna Pi lists, low
akit kb add-folder FOLDER --area AREA [--name N] [--description T] [--yes] [--json]
                                                   # a note for another repo (kind service, repo:
                                                   # its remote) or a folder without git (kind
                                                   # folder), path: the folder, the README's first
                                                   # line; without --yes it shows the note, --yes
                                                   # writes and commits it. Only when the user asked
                                                   # for it; otherwise propose the note
akit kb history NOTE|MAP [REV] [--limit N] [--json]
                                                   # every version from the base's git, renames
                                                   # followed, newest first; with REV (a hash from
                                                   # the list) that version's text; a removed note
                                                   # or map by its id
akit kb restore NOTE|MAP REV [--yes] [--json]      # put a version back (a removed one too): without
                                                   # --yes the diff; --yes backs up, writes and
                                                   # commits "Restore …", a new version, so it can
                                                   # be undone the same way. Only when the user
                                                   # asked for this rollback
akit kb rm NOTE|MAP|AREA [--yes] [--json]          # a note, map or whole area to the Trash, one
                                                   # commit; without --yes it only shows what goes
akit kb pi-template [--yes] [--json]               # the core layer's section about the base, for Pi
                                                   # only (templates/kb-pi.md, a brain commit); then
                                                   # akit apply --home; again: "already set"
akit kb seed [--world NAME] [--json]               # the sample base (world sample): made-up notes
                                                   # that show every feature, separate from yours
akit kb seed --remove [--world NAME] [--yes] [--json]
                                                   # the whole sample base to the Trash
```

## Rules

- Never put secrets in fields, templates or skills.
- Never edit `projects/*/answers.json` or `lock.json` by hand; akit writes them.
- On a work Mac (`akit machine` says so) answers and locks stay in `~/.akit/local/projects`;
  never copy them, project names or work details into the brain.
- Never delete skills or layers without asking; prefer changing a layer over copying it.
"""#
}
