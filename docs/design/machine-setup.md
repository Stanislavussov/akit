# Machine setup: diagnostics and onboarding

Status: designed 2026-10-09 from a day of feedback on a work Mac. `akit doctor` built
2026-10-09 (`AKitDoctor`, `Doctor.report`), with the worktree links (see `layers.md`,
"Local-only files and git worktrees"); **Help → Copy Diagnostics** in the app built
2026-10-10 (the same `Doctor.report`, with the app's settings and its project folders, and a
short note at the bottom of the window when the report is on the clipboard); **Help → Report a Bug… / Suggest a Feature…** built 2026-10-11 (`IssueReport`); the **Update** button built 2026-10-17 (`SourceUpdate`). **`akit doctor pi`** and Overview → Pi → **Check Pi…** built 2026-10-24 (`PiDoctor`, see "Pi doctor"). Onboarding in the app is a proposal; the user reviews it
before it is built.

## Problem

On a second Mac (a work Mac) AKit is installed from the repo, but nobody there has the
context of how it was built. When something is missing or broken, the agent on that Mac
can't tell what AKit expects, so the fix waits for the home Mac and an update. And AKit
guesses tools and folders; when the guess is wrong, nothing says so.

## `akit doctor`

A read-only report for an agent (or a person) on any Mac. It prints what AKit sees and
what is wrong, never a secret (no auth files, tokens, MCP env or header values,
`settings.local.json`).

| Section | Shows |
|---|---|
| AKit | version, the source folder of the build, `~/.local/bin/akit` and `~/Applications/AKit.app` present |
| This Mac | personal or work, `machine.json` problems, where project records are kept |
| Brain | path, exists, git repo, remote, ahead/behind, problems of its layers |
| Tools | each harness found: config folder, version; `PI_CODING_AGENT_DIR` |
| Project folders | the roots setting, how many projects found |
| Projects | each set-up project: its folder on this Mac or "not on this Mac", local only or committed, exclude block present (or broken, with the fix by hand: `akit apply` can't fix it), worktrees and the links each one lacks; a problem when the brain changed since the last Apply (files a plain Apply would change; this Mac's saved answers only), and the same for the home folder and the core layer (2026-11-02) |
| Logs | crash reports of AKit in `~/Library/Logs/DiagnosticReports`, the newest three by name and date; `~/.akit/backups` size |

A line starting with `!` is a problem, with what to do. Exit code 0 even with problems
(it is a report, not a check). The `akit` skill that a new brain gets says: when AKit
doesn't behave, run `akit doctor` first.

In the app: **Help → Copy Diagnostics** puts the same report on the clipboard, to paste
into an agent session.

**Help → Report a Bug…** and **Help → Suggest a Feature…** (2026-10-11, `AKitDoctor/IssueReport.swift`)
open GitHub's new-issue page for AKit in the browser, with a label and a template in the link:
the sections to fill in, the AKit version and the macOS version. AKit sends nothing and needs
no token; the user posts the issue. GitHub applies the label (`bug`, `enhancement`) only for
people who may label issues in the repository; other issues arrive without one. The diagnostics report is not put into the link: it names
the user's projects and the issue is public, so the bug template only asks for it.

## State checks

Status: rules SC1–SC4 accepted by the user 2026-12-15 ("an AKit doctor that looks at the
state and finds what is invalid"), with the user's setting of the same day: the doctor names
only what keeps AKit from working; no false alarm, nothing merely untidy. SC1 is built and in
the report (`AKitDoctor/StateFiles.swift`, the State section). Under that setting SC2 keeps only
a project's answers that can't apply, and SC3 is dropped (both accepted by the user 2026-12-15).
SC2 is built (`Doctor.applyLine`), with the line the user approved 2026-12-15 (below).

Trying the doctor on a real Mac under that setting found a false alarm, now fixed: run
worktrees of a deleted repository were named as having uncommitted changes, with advice that
can't be followed (flows.md, F8); `FlowWorktreeCleanup.Worktree.unreadable`.

Some of AKit's own files hold what it can't work without: the person's settings and the
project records. A reader that can't parse one skips it without a word or refuses until it is
fixed: a project whose `answers.json` is broken drops out of the Brain screen, broken
`mcp-off.json` stops the MCP switches, broken lines of `sends.jsonl` make the Lab limit count
less. `akit doctor` names them.

| Rule | The doctor reports |
|---|---|
| SC1 Files that don't parse | each such file that isn't JSON, with the parser's reason; for the send log, how many of its lines aren't |
| SC2 Answers that can't apply | a project, or the home folder, whose Apply is refused: the first reason (a layer or skill the brain no longer has, a folder where AKit links) and how many more; `akit plan` lists them all. Before, the doctor was silent there and called a refused home folder up to date |
| SC3 Leftovers | dropped: folders of removed features and old backups stop nothing |
| SC4 A report only | the doctor stays read-only with exit code 0; each line says what to do; no `--fix` for now |

SC1 reads, under `~/.akit`: `skills-lock.json`, `harnesses.json`, `mcp-off.json`,
`insights.json`, `corrections/state.json`, `local/backup.json`, `local/knowledge/focus.json`,
`lab/settings.json`, the lines of `lab/analysis/sends.jsonl`, and each project's `answers.json`
and `lock.json` among the project records (the brain's `projects/`, or `~/.akit/local/projects`
on a work Mac). It parses with `JSONDecoder`, as the readers do, so what they accept is no
problem (`JSONSerialization` refuses a few such files); a last line of the send log without its
newline may be being written and doesn't count. No content is shown. Not read, since losing one
stops nothing or something else reports it: caches (`mcp-checks.json`, `cache/`), dismissals
(`attention.json`, `local/insights/dismissed.json`, a project's `dismissed.json`), usage
summaries, Lab and review runs (a broken review an agent wrote is an Attention item already),
knowledge chats; `config.json` (`akit` and the app stop with its error), `machine.json`,
`local/knowledge/bases.json` and `local/skill-modes.json` (their own doctor lines),
`local/pi-capabilities.json` (the doctor writes it), `env.sh` (names of secrets), the index
(its own schema check), the harnesses' files (`akit doctor pi`).

The report's State section, after Logs:

```
State
  9 files of AKit's state read
! ~/.akit/lab/settings.json isn't JSON (Unexpected end of file); AKit can't use it. Fix it by hand.
! ~/.akit/lab/analysis/sends.jsonl: 2 of 120 lines aren't JSON; AKit skips them. Fix them by hand.
```

SC2's line, in the Projects section (wording approved by the user 2026-12-15):

```
! github.com/me/app: can't be applied (Layer “old” is not in the brain, and 1 more); see akit plan ~/Projects/app.
! home folder: can't be applied (.claude/skills is a folder with 1 item (mine)); see akit plan --home.
```

## Pi doctor

Built 2026-10-24 (`AKitDoctor/PiDoctor.swift`; the app's `PiDoctorSheet.swift`). The user asked for
a doctor only for Pi that does what Claude Code's does. `claude doctor` (2.1.310) checks the
running version, install method, several installations, ripgrep and auto-updates; its in-session
`/doctor` adds invalid settings files, bad values of known environment variables, MCP config
errors, too-large CLAUDE.md (over 40,000 characters), unreachable permission rules, plugin and
keybinding problems, each with what to do. `akit doctor pi` is the same shape with Pi's facts,
all from the docs shipped in Pi 1.0.4 (and its `dist/` where the docs are silent):

| Section | Checks | Backed by |
|---|---|---|
| Install | `pi` on PATH and its `--version`; every `pi` on PATH, a warning for more than one real installation (a `shims` folder of mise or asdf is not one); `PI_CODING_AGENT_DIR` and `PI_CODING_AGENT_SESSION_DIR` when set; the config folder | `environment-variables.md`, `configuration.md` |
| Settings | `settings.json` (global and each Pi project's `.pi/settings.json`) parses; a key not in the settings reference is a warning ("unknown key"); a value outside a documented set (thinking levels, modes, ranges like `outputPad` 0–1) is a problem; a global-only key in a project is a warning; the default model; `models.json` parses (never shown) | `settings.md` (keys and values), `dist/core/settings-manager.d.ts` (`lastChangelogVersion`, `trackingId`, `deviceId` Pi writes itself), `models.md`, `dist/core/model-config.js` (comments allowed) |
| Environment | Pi's variables with documented values (`PI_TELEMETRY`, `PI_CACHE_RETENTION`, `PI_HARDWARE_CURSOR`, `PI_HYPERLINKS`, `PI_IMAGE_PROTOCOL`, `PI_TRUE_COLOR`, `PI_TUI_ESC_TIMEOUT`); the others shown when set (URLs only as "set") | `environment-variables.md` |
| MCP servers | `mcp.json` (global and projects) parses, `mcpServers` is an object; per server the rules Pi applies: name, `command` or `url`, `type`, SSE refused, `exposure`, `enabled`, `timeout`, args/env/headers types, names that differ only in `-` and `_`, project overrides; a stdio command not found; `env` and `headers` only by key name | `mcp.md` "Configuration rules", `validateMcpServerConfig` in `dist/core/mcp-servers.js`, `OVERRIDE_KEYS` in `dist/extensions/mcp/config.js` |
| Packages and extensions | each `packages` entry installed (AKit's `PiPackages`: `<Pi dir>/npm/node_modules/<name>`, `<Pi dir>/git/<host>/<path>`, a local path); `extensions` entries exist; each item of `extensions/` is a `.ts`/`.js` file or a folder with `index.ts`, `index.js` or a `package.json` whose `pi.extensions` exist (else a warning: Pi loads nothing from it) | `packages.md`, `settings.md` "Resources", `extensions.md`, `discoverExtensionsInDir` in `dist/core/extensions/loader.js` |
| Skills | what `SkillScanner` finds for Pi in the global skills: no description (a problem: Pi skips it), the name rule, long descriptions, collisions; name ≠ folder as a warning (Pi doesn't mind, other Agent Skills tools do); the size of the listing | `skills.md` |
| Context | the global instruction file Pi loads (`InstructionScanner`), a warning over 40,000 characters (Claude Code's `/doctor` line; Pi has none); `SYSTEM.md`, `APPEND_SYSTEM.md` | `configuration.md` |
| Keybindings | `keybindings.json` parses, each value a key or a list, each key in the documented syntax | `keybindings.md` |
| Context from recent sessions | AKit's session index (imported first, like `akit stats`), Pi sessions of the last 30 days: global skills Pi sees with no call and MCP servers whose tools Pi never called, both only past `akit recommend`'s bar (20 sessions on 14 days); the ≈ tokens (characters / 4) of the global instruction file per request; `##` sections the model gets twice in the folders Pi worked in (`InstructionView.duplicates`). Each suggestion is an `akit` command that shows the change and writes only with `--yes` (`akit skills set … --harness pi --state off`, `akit mcp set … --harness pi --off everywhere`, `akit instructions remove FILE --line N`, new: a thin CLI over `InstructionEdit`, the core of Remove This Copy…); the sheet opens the screen with the same action. Never "unused" for a section: sessions don't record that | `skills.md` (Pi records no skill list: `PiFacts`), `InsightsStats.activity`, `ToolStats.report(harness:)` |
| Servers and sign-in (live) | only with `--live` or **Check Servers and Sign-In**: the connection check of MCP Servers → Connection (`MCPCheck.requests` + `MCPCheck.run`: `pi mcp list --json` in the home folder with the login shell's environment; results saved in `~/.akit/mcp-checks.json` by `MCPCheckStore`, so the screen shows the same), and `pi auth check --provider <defaultProvider> --json --no-refresh` (never `--credentials`; 30 s). Pi's config errors from that JSON are not shown here: `MCPCheck` reads only the servers, and the offline MCP section checks the same rules | `mcp-check.md`, `cli.md` |

Lines are ok, warning (`?`) or problem (`!`), each problem with what to do (`→`); the text ends
"No problems found." when there is none. `akit doctor pi` exits 1 on a problem; `--json` gives the
sections. `akit doctor` adds one line to its Tools section ("Pi setup: N problems, M warnings").
The app's sheet shows the same lines with colored icons, Copy Report and Refresh.

Every fix is an `akit` command (decided by the user, 2026-10-24: "everything must go through
akit"), added where it was missing, each showing what it does first and acting only with `--yes`:

| Fix | Command | In the app |
|---|---|---|
| A package not installed / gone | `akit pi packages install [SOURCE] [--project PATH]`, `akit pi packages remove SOURCE` (run `pi update --extensions`, `pi install`, `pi remove`; `PiCommands`) | Install… / Remove… on the doctor's lines and on Overview → Pi → Packages |
| An MCP server needs sign-in | `akit mcp login NAME --harness claude\|pi [--project PATH]` over `MCPApprove.signIn` (the harness's own `mcp login` with the login shell's environment; it keeps the credentials) | Sign In… on the live line: `AppModel.signInMCP`, the same as MCP Servers → Connection → Sign In… |
| A `direct` server Pi rarely calls | `akit mcp set NAME --harness pi --exposure deferred` (`MCPSwitches.exposurePlan`: `SettingsFile`, diff, backup, refused if changed). mcp.md: direct tools are declared in every request, deferred ones only after `tool_search` loads a match | MCP Servers → Switches → Exposure → Change |
| A section the model gets twice | `akit instructions remove FILE --line N` | Instructions → Remove This Copy… |

Left outside: provider sign-in (`/login` inside Pi; the line says so and to re-check with `akit
doctor pi --live`), broken JSON (a hand edit at the place the parser names), reinstalling Pi (npm).
Not detected: sections that repeat a skill's text.

Not checked: whether Pi trusts a project (`trust.json`), the session folder's contents, themes and
prompt templates, the latest Pi version (that needs the network).

## Updating AKit from its source folder

Built 2026-10-17 (`AKitDoctor/SourceUpdate.swift`, the app's `AppUpdate.swift`). A copy of
AKit knows the folder, branch and commit it was built from (`BuildInfo.plist`). When that
branch in that folder has commits after the build's commit (a feature merged into `master`
in `~/Projects/akit`), the sidebar shows **Update to <version>** above the build badge, and
**AKit → Update to …** does the same. It runs `make install` there for the copy in
`~/Applications` (`make build` for a Debug copy in a worktree's `build/`), starts the new app
and quits; a failed build leaves the running app open with the reason.

- Revised 2026-10-23 (the user: a release pushed from one Mac never showed on the other): the
  check runs `git fetch --tags <remote> <branch>` of the branch's upstream first (no password
  prompt, `GIT_TERMINAL_PROMPT=0`, SSH in batch mode added to the user's own SSH command; offline
  it just finds nothing), and an upstream ahead of the folder is an update too. The fetch writes
  objects, the remote-tracking ref and tags into the repository (no auto gc, no FETCH_HEAD); the
  working files don't change. Update then runs `git pull --ff-only` before `make install`; a
  folder with commits of its own on top isn't pulled (its own commits are the update, and the
  tooltip says how many upstream commits to merge by hand), and a failed pull shows git's reason.
- A copy installed from a release zip (`install.sh` without a checkout) has no source folder.
  Since 2026-10-25 (the user: the button showed on the developing Mac only) it asks GitHub's
  `releases/latest` (`ReleaseUpdate`, public repo, no token): a release is newer when its tag
  differs from the build's (and from the one Update installed last, kept in the app's defaults)
  and it was published after the build. `make release` builds only at a date tag with a clean
  tree, so a zip's tag is its release's; the installed tag stops a loop for a zip made otherwise. The button says **Update to <version>** and "New release on GitHub";
  Update downloads `AKit.zip` (https only), checks it holds AKit.app with the bundle id
  `dev.ussov.akit` and its executable and `akit`, copies the app next to the running one,
  renames the old one aside, the new one in place (the old one back on failure), then the old one
  to the Trash; `akit` into `~/.local/bin` (a failure there only warns: the app is in place and
  AKit restarts); removes the quarantine and restarts; it doesn't run `akit setup`. Leftovers of a
  crashed update are removed first. GitHub allows 60 unsigned calls an hour, so a release copy
  checks every 15 minutes and on activation at most as often (Check for Updates at once); a
  failed check (offline, the limit) keeps the release found before.
  A release zip is the build without `AKitSourcePath` in `BuildInfo.plist` (`AKIT_DIST=1`). A new
  version still needs `make release` and `gh release create <tag> dist/AKit.zip`, not only a
  pushed tag.
- Checked at launch, every 5 minutes, when AKit comes to the front (at most every 20 s) and
  with **AKit → Check for Updates**.
- Another branch checked out in the folder: no button, a build would be of that branch.
- Uncommitted changes to tracked files: the update asks first (**Update Anyway**), since
  another agent session may be working in the main checkout.

## Onboarding (proposal)

A required first-run sheet in the app, **Set Up This Mac**, also reachable from Settings
(**Run Setup Again…**). It replaces guessing with answers the user confirms. Defaults are
preselected from what AKit detects; the sheet only needs a click when detection is right.

| Step | Asks | Preselected from |
|---|---|---|
| Tools | which agents are used (Claude Code, Pi, Codex, OpenCode, custom) and what makes worktrees (Pi, herdr, Orca, Claude Code, `git worktree add`) | installed harnesses; worktree folders seen in session history |
| Folders | project folders; Pi's agent folder | the current setting; parents of projects in session history |
| This Mac | personal or work; for work, local-only projects by default | `machine.json` |
| Brain | its path; clone, create, or later | the current setting |

What the answers change: Set Up Project's default targets (the tools picked, not every
installed harness); the folders scanned; for a worktree tool that can run a command after
it makes a worktree, the sheet shows the line to add (`akit worktrees sync`).

The sheet comes back when a picked tool or folder is no longer found. Saved in
`~/.akit/onboarding.json` (no secrets, never in the brain).
