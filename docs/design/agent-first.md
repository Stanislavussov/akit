# Agent-first settings: the UI shows, the agent can do the same

Status: 2026-12-13, planned with the user; the user accepted this doc and decisions AF1–AF7 the
same day (all recommended options; AF5's reading for the existing `lab policy allow` and `limit`
is still open). Steps 0, 1 and 2 built 2026-12-13. The boundary between AKit and the harness and
AF8–AF12 accepted the same day (AF9 and AF10 revised the same evening: the source stays where
the harness reads it); `akit import skills`, `akit layer new` and `akit layer skill add` were built
ahead of step 3 on a branch and wait for the Brain screen's fate. The Skills screen shrank (AF11)
on the same branch 2026-12-13, and code review took its roles from `.agents` there on 2026-12-14
(AF12). Next: the review of the other modules. Steps 3–5 are not started. The parity table was
checked against `origin/master` @ `cf17bbbe` on 2026-12-13; rows that could not be checked say
"(unverified)".

## Goal

The user's goal (2026-12-11): AKit is a visualization of the settings of the agents. Claude Code,
Pi and other harnesses manage every setting through the `akit` command and the `/akit` and
`/akit-context` skills. What an agent changes and what a click in AKit changes must be the same
change. The UI shows every setting and may still change, browse and search, but each change goes
the way an agent's goes: the same AKitCore function and the same file.

So "agent-first" means one path, not an agent behind every click (see [Not doing](#not-doing)).

```
   AKit (SwiftUI)                         Claude Code / Pi
   a click ──► AppModel ──┐         ┌──── akit … (preview) ── --yes
                          ▼         ▼
                  one AKitCore function: plan → apply
                          │  (backup, diff, refuse if the file changed)
                          ▼
     a text file: ~/.akit/…, the brain, the knowledge base, the harness's own file
                          │
                          └──► watcher ──► the app shows it within 2 s
```

## Rules

1. **Settings live in files.** A setting is saved in a text file (JSON or YAML) under `~/.akit/`,
   in the brain, in the knowledge base or in the harness's own file. UserDefaults keeps only view
   state and consents (see [Kinds of state](#kinds-of-state)).
2. **One core function per change.** Each change the UI makes is one AKitCore call, usually
   `plan` then `apply`. The `akit` command calls the same function, shows the preview and writes
   with `--yes`. A sequence of several core calls lives in the core, not in a view or `AppModel`.
3. **`--json` is honest.** A reading command that takes `--json` prints JSON. A command without
   JSON output refuses `--json` with an error and never ignores it (AF4).
4. **The skills describe every command.** Each command in `akit --help` and the nested help texts
   is described in `/akit` (`AKitBrain/AKitSkill.swift`) or `/akit-context`
   (`AKitBrain/AKitContextSkill.swift`), or is on the short list of service commands:
   `record-session`, `rate`, `loop-check`, `skills resolve`, `lab run`.
5. **The UI sees outside changes.** The app notices changes to the brain, `~/.akit`,
   `~/.claude/settings.json`, `~/.claude.json`, `~/.pi/agent/` and the knowledge base's files
   (hidden `.spaces.json` and `notebook/.tabs.json` too) and reads them again within 2 s.
6. **One base config.** The app and the command find the same brain and the same project folders
   in one file, `~/.akit/config.json` (AF1).
7. **Simple and minimal, run from any harness.** AKit stays simple, so it is clear how it works
   (the user, 2026-12-13). Everything is done from any harness (Claude Code, Pi or another)
   through `akit` and its skills; the app is for looking, with simple switches. Removing or merging
   a screen, setting or option is preferred to adding one, and nothing is added without a need.

Guardrails, which the rules don't override:

- **Secrets.** The command never prints a secret (Keychain items, `auth.json`, MCP env and
  headers) and never takes one as an argument. It works with `${VAR}` references and "set in
  Keychain: yes/no". Set Variable… and the OpenRouter key stay a person's actions in the UI
  (`CLAUDE.md`, Safety).
- **Consents.** The agent can't change a consent that guards against the agent itself (Ask before
  Ask AKit sends, Ask Pi's Don't ask again). No command sets them (AF6).
- **Person-only.** `kb accept` and `kb reject` stay person-only (K22, `knowledge.md`); Accept of a
  map proposal gets the same person-only command, never an agent's auto-accept.

## Boundary: AKit and the harness

Accepted by the user on 2026-12-13 (AF8). The harness runs; AKit lays out and shows. The rules are
checked in order; the first that fits decides.

1. **Secrets, accounts and work data stay on the machine.** Keys, `auth.json`, MCP env and headers
   live only in the harness's files or the Keychain; AKit never copies them. Work rules and data
   live only in what doesn't leave this Mac: `~/.agents/local/` or a local layer.
2. **Code the harness runs is the harness's.** Pi extensions, Claude Code hooks and the guardrails
   are edited as code, with their own tests and git; AKit doesn't write them. The exception is
   AKit's own integration code (`akit-record.ts`, `akit-flow`, `akit-skill-modes.ts`), which AKit
   installs and removes.
3. **Text for agents that the user writes lives where the harness reads it.** Skills in
   `~/.agents/skills` or a project's `.agents/skills`, the shared instructions in
   `~/.agents/AGENTS.md`, under git. AKit doesn't copy or render them: it lists them and switches
   them (rule 4), and an agent edits them in place.
4. **What is on where is set in one place, AKit.** Skills on or off and auto or manual, MCP servers
   on or off, Pi packages, for the user's own content and for others'. AKit writes them in the
   harness's format, with a preview and a backup. Others' content (skills.sh, what Herdr or a plugin
   installs) stays where it was installed; its lock is its source.
5. **The harness's other settings are the harness's.** Model, permissions, hooks, theme, sessions:
   AKit shows them and doesn't write them.

AKit's own data (knowledge bases, notebook, review, lab, flows, Meetings, `config.json`) is all
AKit's. MCP server definitions stay in the harness's file by rule 1 (they hold env); AKit edits and
switches them.

What the boundary changes (2026-12-13):

- **The Skills screen** (AF11, built 2026-12-13) shows the skills of `.agents` (`~/.agents/skills` and the projects'
  `.agents/skills`) and switches each between Auto and Manual (`SkillInvocation`); skills.sh
  becomes a tab of it, not a sidebar item. Its other actions leave the screen (Edit, Show and
  Import in the brain, Move to Project or Global, Move to Trash, Port to Pi, Remove Everywhere,
  Resolve Duplicate, Mode Here and its Pi extension, all global skills Auto or Manual, the Claude
  and Pi switches); their commands stay. Skills of Claude plugins, claude.ai and Pi packages, and
  real folders in `~/.claude/skills`, are not listed; `akit skills state` still shows them.
- **Code review** (AF12) takes its roles (`review-*` skills) and the skills they link from
  `.agents` instead of the brain's `layers/review`. Built 2026-12-14: a global role is a Manual
  skill in `~/.agents/skills`, the scenarios and `review.yaml` sit in `~/.akit/local/review`
  (the user's choice), Review → Roles and Scenarios only show them, and an agent changes them in
  the file or with `akit review role|scenario|defaults …`. `~/.agents` got its own git (no remote,
  `local/` ignored) the same day.
- **The brain's layers and render** (the home's `core`, the one project `col-fe`), the Brain
  screen, Flows' rendering, layer evals and how `/akit` and `/akit-context` are installed are
  decided in the review of the other modules; until then they work as before. The shared
  instructions stay `~/.agents/AGENTS.md`, linked into the harnesses (AF9).

## Kinds of state

| Kind | What it is | Where it lives | Who changes it | Examples |
|---|---|---|---|---|
| Setting | A saved choice that changes what AKit or a harness does | A text file: `~/.akit/…`, the brain, the knowledge base, the harness's file | Agent or person, through one core function; the command shows a preview, `--yes` writes | brain folder, project folders, review language, translation model, scrub patterns, a feature's model |
| Operation | A one-time change of files | Whatever the operation writes | Agent or person: `plan` → `apply`, preview, `--yes`; some are person-only | Apply a layer, move a skill, delete an MCP server, accept a proposal |
| View state | How a screen looks; changes nothing outside the app | UserDefaults / `@AppStorage` | The person, in the app; no command | `review.log.expandAll` (`Review/ReviewView.swift:24`), `knowledgeNoteListHidden` (`Knowledge/KnowledgeView.swift:21`), `proposalDiffWhole` / `proposalDiffSize` (`Knowledge/ProposalDiffView.swift:150-151`), `brain.global.source` (`GlobalInstructionsView.swift:18`), open areas and folded groups (`Knowledge/KnowledgeModel.swift:35, 47`), `worklogShowWeekend` (`WorkLog/WorkLogModel.swift:288`), the last skill of Rewrite with Skill… (`InstructionsView.swift:1076`), AKit Todo's tab and Keep on Top (`AKitTodo/TodoModel.swift:20, 26`) |
| Consent | A guard against the agent itself | UserDefaults, or a file marked person-only | The person only; no command sets it | Ask before Ask AKit sends (`SettingsView.swift:23, 198-211`; `AskAKit.swift:179-221`), Ask Pi's Don't ask again (`Knowledge/KnowledgeAskPanel.swift:189-201`) |

AKit's own bookkeeping, like the installed release tag (`AppUpdate.swift:65, 127`) and Meetings'
processing time estimates (`MeetingsCore/ProcessingEstimate.swift:46-52`), is not a choice and is
treated as view state.

Settings that were in UserDefaults and move to files: the brain folder and the project folders
(step 1, built: `~/.akit/config.json`; the app moves its old keys there once and then removes them,
and the command reads the old keys only while the config lacks them), the model, thinking and
language of each feature (step 3, listed in the table), Agent Reports' sections and the skills.sh
folder (step 3).

## Decisions

Accepted by the user on 2026-12-13 (the recommended option of each).

- **AF1. Base config:** `~/.akit/config.json` (`brain`, `projectRoots`, later `skillsShFolder`),
  read and written by `AKitConfig` in `AKitFoundation` with `FileLock` and an atomic write. Not a
  field in `~/.akit/machine.json`.
- **AF2. Models of features:** a `models` field in `LabSettings` (`~/.akit/lab/settings.json`),
  keyed by feature (`ask-akit`, `instructions-review`, `instructions-rewrite`, `worklog-fill`,
  `agent-reports`, `kb-ask`). `translationAgent`, `knowledgeCheckAgent` and
  `knowledgeCheckModels` stay separate fields. Not a separate `models.json`.
- **AF3. Meetings from the command:** `AKitCommandLine` depends on the `MeetingsCore` package
  (no cycle: Meetings doesn't depend on AKitCore). Changing `AKitCore/Package.swift` still needs
  the user's approval first, as do the other new `AKitCommandLine` dependencies of step 4.7.
- **AF4. `--json` without JSON output** is an error (exit ≠ 0), not a warning.
- **AF5. Sending policy and scrub:** the agent may only widen protection: adding a scrub pattern
  is the agent's, removing one is person-only. Open: whether this also makes the existing
  `akit lab policy allow` (which `/akit` tells agents to run for local Claude Code reviews) and
  raising the monthly limit (or `none`) person-only; until the user decides, they stay as built.
- **AF6. Consents** of Ask AKit and Ask Pi get no command.
- **AF7. Order:** steps 0 → 1 → 2 → 3 → 4 → 5; inside step 4, MCP, layers and Instructions first.
  Changed 2026-12-13: AF11 and AF12 come before step 3.

Accepted on 2026-12-13, with the [boundary](#boundary-akit-and-the-harness):

- **AF8. Boundary:** the harness runs, AKit lays out and shows; the five rules of the boundary.
- **AF9. Shared instructions** stay in `~/.agents/AGENTS.md`, linked into the harnesses; not moved
  into the brain (revised the same day; the first answer was the brain's core layer).
- **AF10. The user's own skills** stay in `~/.agents/skills`, not in the brain; no `work` layer
  (revised the same day).
- **AF11. The Skills screen** lists the skills of `.agents` and switches Auto or Manual; skills.sh
  is a tab of it; the other actions leave the screen, their commands stay.
- **AF12. Code review** takes its roles and the skills they link from `.agents` (built 2026-12-14;
  scenarios and `review.yaml` in `~/.akit/local/review`; Roles and Scenarios only show).

## Parity table

The living inventory: each change the UI makes, the core function behind it and its command.
Status, the first word of the last column:

- `built`: a command over the same core function; an agent may run it.
- `person-only (CLI)`: the command exists, its help says "for a person only"; an agent runs it
  only when the user asked for that action.
- `person-only (UI)`: no command by design, for the reason given.
- `missing`: no command yet; the step that adds it.
- `view-state`: no command (see [Kinds of state](#kinds-of-state)).

The step 5 test checks that every `built` command is in `akit --help`. When a feature is added,
its rows are added here in the same commit.

### Settings

| UI action | Core function | Command | Status |
|---|---|---|---|
| Settings → Brain repo → Choose… / Reset to Default | `AppModel.brainPath` → `AKitConfig.update` (`AppModel.saveConfig`) | `akit config set brain DIR`, `akit config reset brain`; `--brain DIR` per call | built — every command's brain is `Brain.root(env:)` |
| Settings → project folders: Add Folder… / Remove / Reset to Default | `AppModel.projectRoots` → `AKitConfig.update` (`AppModel.saveConfig`) | `akit config set project-roots DIR…`, `akit config reset project-roots`; `AKIT_PROJECTS_ROOT` for one run | built — the command scans every folder (`AKitConfig.projectRoots`) |
| Settings → This Mac is / Make Personal | `AppModel.setMachine` → `MachineProfile` (`AppModel.swift:173`) | `akit machine [work [--name NAME] \| personal]` | built |
| Settings → Commit name / Commit email | `AppModel.setBrainIdentity` (`AppModel.swift:186`), the brain's git config | — (`git -C <brain> config` works) | missing — not in a step yet |
| Settings → Back up knowledge and meetings to the brain | `BrainBackup.setEnabled` (`SettingsView.swift:140`) | `akit config set backup on\|off` | built |
| Settings → Knowledge base folder: Choose… / Move Base… / Reset to Default | `KnowledgeBase.setFolder` / `move` / `resetFolder` (`Knowledge/KnowledgeSettingsSection.swift:107-142`) | `akit kb path [WORLD] --set\|--move\|--reset` | person-only (CLI) — moves the base |
| Settings → Knowledge check model | `LabSettings.knowledgeCheckAgent`, `knowledgeCheckModels` | `akit kb check-model [MODEL [THINKING]] [--harness]` | person-only (CLI) — marked so (`KnowledgeCommand.swift:1025`) |
| Settings → Lab → Review language | `LabSettings.update` → `reportLanguage` (`SettingsView.swift:169, 186-189`) | `akit lab settings language LANG`; `--language` per run | built |
| Settings → Translation model | `LabSettings.update` → `translationAgent` | `akit translate model [HARNESS [MODEL [EFFORT]]]` (`TranslateCommand.swift:134-149`) | built |
| Settings → Sending policy: allowed destinations | `LabSettings.allowedDestinations` | `akit lab policy allow\|remove HARNESS PROVIDER ACCOUNT ORG` | built — whether AF5 makes `allow` person-only is open |
| Settings → Sending policy: Pi accounts | `LabSettings.piAccounts` | `akit lab policy pi-account PROVIDER ACCOUNT ORG` | built |
| Settings → Sending policy: monthly limit | `LabSettings.monthlyLimit` | `akit lab policy limit DOLLARS\|none` | built — whether AF5 makes raising it and `none` person-only is open |
| Settings → Sending policy: scrub hosts, mask e-mails, extra patterns | `LabSettings.update` → `scrub` (`AKitFoundation/Scrubber.swift:17-22`) | `akit lab policy scrub`, `scrub host\|pattern add REGEX`, `scrub emails mask` | built — adding only; removing a pattern and keeping e-mails are person-only (UI), AF5 |
| Settings → Ask before Ask AKit sends | UserDefaults `AskAKitModel.confirmKey`, `skipConfirmKey` (`SettingsView.swift:23, 198-211`) | — | person-only (UI) — consent, AF6 |
| Ask Pi → Don't ask again | UserDefaults `KnowledgeAskModel.skipConfirmKey` (`Knowledge/KnowledgeAskPanel.swift:189-201`) | — | person-only (UI) — consent, AF6 |
| Overview → custom harnesses (harness editor) | `CustomHarnessStore.update` (`AppModel.swift:1259`) | — | missing — step 4.7 (`akit harness list\|add\|remove`) |

### Models of features

| UI action | Core function | Command | Status |
|---|---|---|---|
| Ask AKit → agent, model, effort | `@AppStorage` (`AskAKit.swift:490-492`) | — | missing — step 3 (`akit models set ask-akit …`) |
| Global Instructions → Model Review… model | `@AppStorage instructions.analyze.*` (`GlobalInstructionsView.swift:750-752`) | `akit instructions analyze --agent --model` per call | missing — step 3 |
| Rewrite with Skill… model | `@AppStorage rewrite.*` (`InstructionsView.swift:1077-1079`) | — | missing — step 3 |
| Work Log → Auto-Fill: model, thinking, language | UserDefaults `worklogFill*` (`WorkLog/WorkLogModel.swift:436-447`) | `akit worklog fill --model --thinking --language` per call | missing — step 3 |
| Agent Reports → model, thinking, language | UserDefaults `agentReports*` (`ErrorAnalysis/AgentReportsTab.swift:55-63`) | `akit reports summarize --model --thinking` per call | missing — step 3 |
| Ask Pi → model, thinking per model | UserDefaults (`Knowledge/KnowledgeAskPanel.swift:60-73, 339`) | — | missing — step 3 |
| Agent Reports → Sections | UserDefaults `agentReportsSections` (`ErrorAnalysis/AgentReportsTab.swift:52`) | `akit reports summarize --section` per call | missing — step 3 (`akit reports settings --sections`) |
| skills.sh → folder kind | `@AppStorage skillsShFolderKind` (`SkillsShView.swift:157`) | — | missing — step 3 (into `AKitConfig`) |

### Brain and layers

| UI action | Core function | Command | Status |
|---|---|---|---|
| Brain → Create Brain Repo | `BrainSetup.create` (`AppModel.swift:204-207`) | `akit init` | built |
| Brain → layers, skills, check | `Brain.load` | `akit layers [--json]`, `akit skills`, `akit check` | built |
| Brain → New Layer… | `LayerWriter.create` (`AppModel.swift:240-245`) | `akit layer new NAME [--description] [--requires]` (an empty layer; fields and templates still by hand) | built |
| Brain → a layer → edit its details | `LayerEditor.update` (`AppModel.swift:281-283`) | — | missing — step 4.2 (`akit layer set NAME key=value`) |
| Brain → a layer → add skills | `LayerEditor.addSkills` (`AppModel.swift:269-271`) | `akit layer skill add LAYER SKILL… --mode auto\|manual` | built |
| Brain → a layer → a skill's Auto / Manual | `LayerEditor.setMode` (`AppModel.swift:275-277`) | — | missing — step 4.2 (`--mode auto\|manual`) |
| Brain → a layer → remove a skill | `AppModel.removeSkill(_:fromLayer:)` (`AppModel.swift:263`) | `akit remove skill NAME --from LAYER` | built |
| Brain → Remove layer / skill | `AppModel.removeLayer`, `removeSkill` (`AppModel.swift:249, 256`) | `akit remove layer\|skill NAME` | built |
| Brain → Import skills | `BrainImport.plan` / `apply` (`AppModel.swift:210-224`) | `akit import skills [NAME…\|--all] [--from DIR] [--layer] [--mode] [--json]` | built |
| Skills → AKit Skills… (AKit's own skills in the brain) | `BuiltInSkills.plan` / `apply` | `akit skills builtin [--yes]` | UI removed (AF11), command kept |
| Sync | `BrainBackup`, `InsightsSync`, `BrainSync` (`AppModel.swift:508`) | `akit sync` | built |
| Knowledge → Pi Template… | `LayerEditor.FileEdit` (`AppModel.swift:288`) | `akit kb pi-template [--yes]` | person-only (CLI) |
| Brain → a layer → Evaluate… | layer evals | `akit analysis control evaluate LAYER` | built |

### Projects

| UI action | Core function | Command | Status |
|---|---|---|---|
| Set Up Project… (plan, Apply) | `ProjectSetup.plan` / `apply` (`AppModel.swift:611, 645`) | `akit plan [--json]`, `akit apply` | built |
| Set Up Project… → saved answers | `ProjectRecords.savedAnswers` | `akit answers` | built |
| Set Up Project… → a skill Auto / Manual / Off | `ProjectSetupSheet.setSkill` in the app (`ProjectSetupSheet.swift:296`) | `--answers FILE` (the whole file) | missing — step 4.3 (`ProjectAnswers.setSkill`, `--skill NAME=auto\|manual\|off`) |
| Set Up Project… → which files Apply writes by default | in the app (`ProjectSetupSheet.swift:432-433`) and again in the command (`AKitCLI.swift:789-795`) | `akit apply --include\|--exclude` | built — two copies of the rule; step 4.3 moves it into the core |
| Brain → core → Update Home Folder… | `ProjectSetup` for the home | `akit apply --home` | built |
| Brain → the project → Forget Project… | `ProjectForget` (`AppModel.swift:622-633`) | `akit remove project [PROJECT\|--home] [--keep-files]` | built |
| Brain → the project → Worktrees, Sync Worktrees | `ProjectWorktrees` (`AppModel.swift:778-784`) | `akit worktrees [--json]`, `akit worktrees sync` | built |
| Move to Project… / Move to Global… | `SkillMove` (`AppModel.swift:669-709`) | `akit move skill NAME --to … \| --to-global` | built |

### Skills

| UI action | Core function | Command | Status |
|---|---|---|---|
| Insights → Skills → Claude / Pi menu (the Skills screen's picker removed, AF11) | `SkillSwitches.plan` / `apply` (`AppModel.requestSkillSwitch`, `applySkillSwitch`) | `akit skills set`, `akit skills state [--json]` | built |
| Skills → Model invocation Auto / Manual | `SkillInvocation.plan` / `apply` (`AppModel.swift:941-1010`) | `akit skills mode NAME auto\|manual --global` | built — no way to pick one of duplicates yet (step 4.6, `--project`) |
| Skills → all global skills Manual / Auto | `SkillInvocation.planAll` / `applyAll` | — | UI removed (AF11); command missing — step 4.6 (`akit skills mode --all-global`) |
| Skills → Mode Here | `SkillModes` | `akit skills mode NAME auto\|manual\|off [--project]` | UI removed (AF11), command kept |
| Skills → Mode Here → Install… (the extension) | `SkillModesExtension` | `akit skills extension install\|status\|uninstall` | UI removed (AF11), command kept |
| skills.sh → Installed here → Move to Trash… (the Skills screen's Delete… removed, AF11) | `SkillRemover.moveToTrash` then `InstalledSkillLock.forget`, two calls in the app (`AppModel.delete`) | — | missing — step 4.6 (one core function, `akit skills trash PATH`) |
| Insights → Remove Everywhere… (removed from the Skills screen, AF11) | `SkillRemoval.plan` / `apply` (`AppModel.swift:724-734`) | `akit remove skill NAME --everywhere [--library]` | built |
| Remove Everywhere… → keep one copy | `SkillRemoval.leaving(_:toKeep:)` (`SkillRemoval.swift:162`, `RemoveEverywhereSheet.swift:339`) | — | UI removed with Resolve Duplicate… (AF11; the sheet's code stays for the module review); command missing — step 4.6 (`--keep PATH`) |
| Remove Everywhere… → Disable Plugin… | `PluginSwitch.plan` / `apply` (`AppModel.swift:743-752`) | — | missing — step 4.6 (`akit skills plugin disable NAME`) |
| Skills → Duplicates → Resolve Duplicate… | `SkillDuplicates` | — | UI removed (AF11); command missing — not in a step yet |
| Brain → the project → New Skill… | `ProjectSkills.create` (`NewProjectSkillSheet.swift:56`) | — | missing — step 4.6 (`akit skills new NAME --project PATH`) |
| Skills → Port to Pi… | `SkillPort` | `akit skills port` | UI removed (AF11), command kept |
| Skills → skills.sh tab → search, install | `AKitSkillsSh` | — | missing — step 4.7 (needs the `Package.swift` approval) |
| Insights → Skill Listing → Raise Budget… | `SkillListing.raise` (`AKitInsights/SkillListing.swift:278`) | `akit stats listing` (reads only) | missing — step 4.6 (`--raise F`) |
| Insights → a recommendation → Apply… / Dismiss | recommendations | `akit recommend apply\|dismiss ID` | built |
| Insights → Changes → Add Mark… | | `akit stats mark` | built |
| Insights → Corrections: Find Pattern…, Apply…, Dismiss, Remove Rule… | `CorrectionRules` (`AppModel.swift:544-560`) | `akit corrections find\|apply\|dismiss\|remove` | built |

### MCP servers

| UI action | Core function | Command | Status |
|---|---|---|---|
| Off Everywhere… / Off in Project… / Turn On… | `MCPSwitches` (`AppModel.swift:1035`) | `akit mcp set NAME --harness … --off\|--on`, `akit mcp state [--json]` | built |
| claude.ai Connectors | `MCPSwitches` | `akit mcp connectors on\|off` | built |
| A Pi server's exposure | | `akit mcp set NAME --harness pi --exposure …` | built |
| Check Connection / Check All | `MCPCheck` | `akit mcp check` | built |
| Sign In… | | `akit mcp login` | built |
| Approve… | `MCPApprove` | `akit mcp approve` | built |
| Add Server… / Edit… | `MCPDraft`, `MCPWriter.plan` / `apply` (`MCPServerEditor.swift:474`, `AppModel.swift:1139`) | — | missing — step 4.1 (`akit mcp add\|edit NAME --json FILE\|-`, `${VAR}` only) |
| Delete… | `MCPWriter.removalPlan` (`MCPServerEditor.swift:416`) | — | missing — step 4.1 (`akit mcp remove`) |
| Undo… after Apply | `MCPWriter.undoPlan` (`MCPServerEditor.swift:516`) | — | missing — step 4.1 (`akit mcp undo`) |
| Copy to Pi… / Copy to Claude Code… | `AppModel.copyTargets` in the app (`MCPCheckViews.swift:58`) | — | missing — step 4.1 (into `AKitMCP`, `akit mcp copy`) |
| The warnings of a server (missing variables, `env.sh`) | `AppModel.warnings(of:)` in the app (`MCPView.swift:610-620`) | — | missing — step 4.1 (into `AKitMCP`, shown by `mcp state`) |
| Whether a server can be edited | `AppModel.canEdit` in the app (`AppModel.swift:1110`) | — | missing — step 4.1 (into `AKitMCP`) |
| Set Variable… | `MCPWriter.storeSecret` → Keychain (`AppModel.swift:1130-1134`) | — | person-only (UI) — a secret value |
| Catalog… | `AKitMCPCatalog` | — | missing — step 4.7 (`akit mcp catalog search`; needs the `Package.swift` approval) |
| Overview → Pi → Packages | | `akit pi packages [install\|remove]` | built |

### Instructions

| UI action | Core function | Command | Status |
|---|---|---|---|
| On This Mac → Instructions | `InstructionScanner` | `akit instructions [FOLDER] [--json]` | built |
| Remove This Copy… | `InstructionEdit` | `akit instructions remove FILE --line\|--section` | built |
| Edit… | `InstructionEdit.editing` (`AppModel.swift:448`) | — | missing — step 4.4 (`akit instructions edit`) |
| Import to Brain… | `InstructionImport` (`AppModel.swift:295`) | — | missing — step 4.4 (`akit instructions import`) |
| Move to Global… / Move to Project… | `InstructionMove` (`AppModel.swift:310-323`) | — | missing — step 4.4 (`akit instructions move`) |
| Rewrite with Skill… | `InstructionRewrite`, with the send check and scrub in the app (`AppModel.swift:427-470`) | — | missing — step 4.4 (the check into the core, then `akit instructions rewrite`) |
| Global Instructions → Edit… | `GlobalInstructions.EditPlan` (`AppModel.swift:353`) | `akit instructions global set FILE\|-` | built |
| Global Instructions → Update Blocks… | `GlobalInstructions.HomeBlocks` (`AppModel.swift:366-373`) | — | missing — step 4.4 (`akit instructions global update`) |
| Global Instructions → Take Over… | `GlobalInstructions.TakeOverPlan` (`AppModel.swift:382-396`) | — | missing — step 4.4 (`akit instructions global take-over`) |
| Global Instructions → Analysis | `InstructionAnalysis.run` with `projects` and `inventory` (`AppModel.swift:408-418`) | `akit instructions analyze`, without them (`InstructionsCommand.swift:284`) | built — the input differs; step 4.4 |
| Global Instructions → Loaded in Sessions | | `akit instructions seen` | built |

### Flows

| UI action | Core function | Command | Status |
|---|---|---|---|
| Flows → list, show, Check | `AKitFlows` | `akit flow list\|show\|check` | built |
| Flows → edit a step, a route, the steps, the flow's fields | `FlowEdit`, `BrainFlows.save` | `akit flow set\|route\|add-step\|remove-step\|move-step\|set-flow` | built |
| Flows → Save | `BrainFlows.save` without the check (`FlowsView.swift:653-663`); the command refuses new check errors (`FlowCommand.swift:259-268`) | the edit commands above | built — the UI skips the check; step 4.5 (`BrainFlows.save(old:new:)`) |
| Flows → a new flow from a template | (unverified) | — | missing — step 4.5 (`akit flow new NAME --template T`) |
| Flows → Layers menu (include in a layer) | `BrainFlows.setIncluded` (`FlowsView.swift:675-678`) | — | missing — step 4.5 (`akit flow include NAME --layer L [--off]`) |
| Flows → Export | `FlowReviewExport` | `akit flow export` | built |
| Runs → list | | `akit flow runs` | built |
| Runs → Stop | `FlowRunSteps.requestStop` (`RunsView.swift:184`) | — | missing — step 4.5 (`akit flow stop RUN`) |

### Activity and Error Analysis

| UI action | Core function | Command | Status |
|---|---|---|---|
| Now → Attention → Dismiss / restore | `AttentionDismissals` (`AKitAttention/Attention.swift:152`) | `akit attention` (reads only) | missing — step 4.8 (`akit attention dismiss\|restore`) |
| Sessions → list, a session's Overview | `SessionExport`, `SessionOverview` | `akit sessions import` only | missing — step 4.8 (`akit sessions list\|show`) |
| Error Analysis → a mode → Split… | `ModeStore.split(_:named:)`: ids from the names, the parent's kind; the app and the command call it | `akit analysis mode split` | built |
| Error Analysis → a mode → remove an exemplar | (unverified) | `akit analysis mode exemplar ID SESSION#NOTE` adds only | missing — step 4.8 (`--remove`) |
| Error Analysis → Bootstrap → remove a note, reopen a session | (unverified) | `akit analysis bootstrap label` | missing — step 4.8 (`--remove-note ID`, `--reopen`) |
| Error Analysis → Evals → Add to Layer Set… → new set | `LayerSetPicker.add` in the app (`ErrorAnalysis/LayerSetViews.swift:22`) | `akit analysis layer-set` | missing — step 4.8 (`layer-set LAYER create`) |
| Error Analysis → Cluster, First Modes | `Clustering.cluster` then `apply`, in the app (`ErrorAnalysis/AnalysisSends.swift:20-28, 88-91`) | `akit analysis bootstrap first-modes` | built — the sequence lives in the app; step 4.8 moves it into the core |
| Error Analysis → Review Queue → Unclear | in the app (`ErrorAnalysis/ReviewQueueTab.swift:207-212`, unverified) | (unverified) | missing — step 4.8 |
| Error Analysis → Agent Reports | `AgentReports` | `akit reports`, `summarize`, `list`, `show` | built |
| Lab → New Run…, Cancel, Remove | `LabRun` | `akit lab new\|cancel\|remove\|list\|show` | built |
| Usage | `AKitUsage` | — | missing — step 4.7 (`akit usage --json`; needs the `Package.swift` approval) |

### Knowledge, Notebook, Work Log, AKit Todo

| UI action | Core function | Command | Status |
|---|---|---|---|
| Knowledge → order of spaces (drag, Move Up / Move Down) | `KnowledgeSpaceOrder.reorder` (`AKitKnowledge/KnowledgeSpaceOrder.swift:42`) | — | missing — step 4.9 (`akit kb space move`) |
| Knowledge → New Area… / New Group… / Move to Group | (unverified) | `akit kb area` edits an area only | missing — step 4.9 (`akit kb new-area\|new-group`) |
| Knowledge → Delete… (note, map, area) | `KnowledgeBase.item` (`AKitKnowledge/KnowledgeBase.swift:485`) | `akit kb rm NOTE\|MAP\|AREA` | person-only (CLI) — a group can't be removed yet (step 4.9) |
| Knowledge → New Note…, New Map…, Add Folder…, Rename… | | `akit kb new-note\|new-map\|add-folder\|rename` | person-only (CLI) |
| Knowledge → Edit, Properties | | `akit kb edit`, `akit kb set` | person-only (CLI) |
| Knowledge → History → Restore | | `akit kb restore` | person-only (CLI) |
| Knowledge → Kinds…, Area Settings…, Focus… | | `akit kb kinds`, `akit kb area`, `akit kb focus --set` | person-only (CLI) |
| Knowledge → Inbox → Accept… / Reject… (a note proposal) | `KnowledgeInbox` | `akit kb accept\|reject ID` | person-only (CLI) — K22 |
| Knowledge → Inbox → Accept… of a map proposal (labels → `[[links]]`) | on the canvas (`Knowledge/MapCanvasView.swift:223`) | — | missing — step 4.9 (into the core; person-only) |
| Knowledge → Add an arrow? (an arrow proposal) | on the canvas (`Knowledge/InboxPanel.swift:350`) | — | missing — step 4.9 (person-only) |
| Knowledge → attach a file to a note | (unverified: no `saveAttachment` on `origin/master`) | — | missing — step 4.9 (`akit kb attach NOTE FILE`) |
| Notebook → new tab, Rename, Delete, order | `KnowledgeNotebook.add` / `rename` / `delete` / `reorder` (`AKitKnowledge/KnowledgeNotebook.swift:99-145`) | `akit notebook tabs` (reads only) | missing — step 4.9 (`akit notebook tab new\|rename\|rm\|move`) |
| Notebook → add a line or task, tick it | | `akit notebook add\|done` | built |
| Notebook → paste an image | `KnowledgeNotebook.saveAsset` (`KnowledgeNotebook.swift:204`) | — | missing — not in a step yet |
| Work Log → add an entry | `KnowledgeWorkLog.add` | `akit worklog add` | built |
| Work Log → Edit…, remove, move an entry | `KnowledgeWorkLog.replace` / `remove` (`AKitKnowledge/KnowledgeWorkLog.swift:201-212`) | — | missing — step 4.9 (`akit worklog edit\|rm\|move`) |
| Work Log → Auto-Fill, hours, Report | `WorkLogFill` | `akit worklog fill\|hours\|report` | built |
| AKit Todo → add a task, tick it | `KnowledgeTodo.add` / `apply` (`AKitKnowledge/KnowledgeTodo.swift:71-103`) | `akit notebook add TAB TEXT --task`, `akit notebook done` | built (unverified: the command doesn't call `KnowledgeTodo`) |
| AKit Todo → edit, reopen, remove a task; its note and pastes | `KnowledgeTodo.apply(Edit)`, `attach` (`KnowledgeTodo.swift:71, 115`) | — | missing — step 4.9 (`akit notebook task edit\|reopen\|rm`) |

### Review

| UI action | Core function | Command | Status |
|---|---|---|---|
| Review → New Review… | `ReviewWorkflow` | `akit review URL…`, `akit review local` | built |
| Review → Send Drafts… / Publish Now… | | `akit review post [--publish]` | built |
| Review → Log…, Debug…, Why Missed? | | `akit review log\|debug\|why-missed` | built |
| Review → a run → Delete… | `ReviewGather.removeWorktree`, `ReviewLinked.removeWorktrees`, `Trash.move`: three calls in the app (`Review/ReviewModel.swift:375-384`) | — | missing — step 4.10 (`ReviewRuns.delete`, `akit review delete RUN`) |
| Roles / Scenarios → new, save, duplicate, reset, Write with AI… | `ReviewConfigEditor` | `akit review role\|scenario new\|save\|duplicate\|reset\|write` | UI removed (AF12), command kept |
| Roles / Scenarios → Link Skill, Add Role, Add to Scenario, the role's order | `ReviewSkillLinks`, `ReviewScenarioRoles` | `akit review role\|scenario link\|unlink`, `akit review scenario add-role\|remove-role\|move-role` | UI removed (AF12), command kept |
| Roles / Scenarios → Delete… | `ReviewConfigEditor.planDelete`, `applyDelete` | `akit review role\|scenario delete` | UI removed (AF12), command kept |
| Roles / Scenarios → Add to Brain | `ReviewConfigEditor.addBuiltIns` | — | removed (AF12): `show` then `save` makes a built-in item global |
| Review Settings… (defaults, a profile) | `ReviewConfigEditor` | `akit review defaults\|profile save --file` (whole file) | built — one key at a time is step 4.10 (`profile set SLUG key=value`, `defaults set key=value`) |
| Review → drafts host → publishes directly (reset) | `ReviewWorkflow.setPublishesDirectly` (`AKitReview/ReviewWorkflow.swift:272`, `Review/ReviewModel.swift:370`) | — | missing — step 4.10 (`akit review drafts-host HOST --reset`) |

### Meetings

| UI action | Core function | Command | Status |
|---|---|---|---|
| Meetings → Settings (models, language, engine, templates, …) | `MeetingsModel.update` → `MeetingsSettings` (`MeetingsUI/MeetingsModel.swift:1329`) | — | missing — step 4.11 (`akit meetings settings [set KEY VALUE]`, AF3) |
| Meetings → OpenRouter key | Keychain | — | person-only (UI) — a secret value |
| Meetings → Record / Stop | distributed notification (`MeetingsBackground/BackgroundControl.swift:15-24`), `akit://meetings/toggle` | — | missing — step 4.11 (`akit meetings record\|stop`) |
| Meetings → list, a meeting | | — | missing — step 4.11 (`akit meetings list\|show`) |
| The record hotkey ⌥⌘R | fixed in code (`MeetingsBackground/GlobalHotKey.swift:5`) | — | missing — step 4.11 (a setting in a file) |
| AKit Todo's hotkey ⌃⌥T | fixed in code (`AKitTodo/TodoApp.swift:44`) | — | missing — step 4.11 (a setting in a file) |

## Divergences found

Places where the app and the command do different things today (checked 2026-12-13). Fixed in
step 0: `akit analysis mode split` gave the new modes the default kind (now
`ModeStore.split(_:named:)` for both); the Meetings screen wrote its in-memory copy of
`settings.json` in `update`, losing an outside edit (now `MeetingsSettings.update(at:_:)` reads the
file first); commands ignored `--json` without a word (now refused). Still open:

- `--answers FILE` returns the file before `--layers`, `--targets` and `--set` are read, so they
  are dropped without a word (`AKitCLI.swift:1885-1891`). Step 4.3.
- Flows → Save writes without the check that `akit flow` runs. Step 4.5.
- `akit instructions analyze` runs without the projects and the inventory the app passes. Step 4.4.
- The default files of Apply are decided twice (app and command). Step 4.3.
- An eval's verdict is saved when its comparison is shown (`BrainView.swift:158`), not when its
  last cell ends, so a command-only run has no verdict badge until the app shows it. Step 4.8.

## Steps

One step is one feature branch (step 4: one per area). A step is done when its checks pass and
this doc and `README.md` say so.

| # | Step | Done when |
|---|---|---|
| 0 | The contract and an honest command: this doc; `--json` refused where there is no JSON (AF4); `--json` for `skills state`, `mcp state`, `doctor`, `instructions`, `plan`, `worktrees`; a test that the skills describe every command; the commands that exist but aren't in `/akit`; mode split keeps the kind; Meetings reads `settings.json` again before `update` | the user accepted this doc; the JSON is valid; the skill coverage test passes; both fixes have tests that fail without them |
| 1 | One base config: `AKitConfig` (AF1); the command scans every project folder; brain and folders resolve `--brain` > config > default, `AKIT_PROJECTS_ROOT` > config > the app's old UserDefaults (one release) > defaults; the app reads and writes the config; `akit config`; `akit lab settings`, `akit lab policy scrub` | after choosing another brain in Settings, `akit layers` shows it; with two project folders `akit skills state` sees both |
| 2 | The app sees agent changes: a watcher on the brain, `~/.akit` (not `index/`, `lab/`), `~/.claude/settings.json`, `~/.claude.json`, `~/.pi/agent/`, 1 s debounce, then refresh; refresh on activation; screens that don't follow the scan (Mode Here, New Skill…, Review, verdict badges); Settings reads its files again; the knowledge watch filter takes `.spaces.json`, `notebook/.tabs.json`, `assets/`; Meetings watches its settings folder | in the installed app each change shows within 2 s without ⌘R |
| 3 | Preferences out of UserDefaults: `LabSettings.models` (AF2) with a one-time move of the old keys; `akit models`; the feature commands take their defaults from it; the screens read and write it; Agent Reports' sections, the skills.sh folder | a search for `@AppStorage` and `UserDefaults` finds only view state and consents |
| 4 | Commands for UI-only operations, in this order: 4.1 MCP, 4.2 layers and import, 4.3 project answers, 4.4 Instructions, 4.5 Flows, 4.6 skills, 4.7 skills.sh, Usage, Catalog, harnesses (new `AKitCommandLine` dependencies: the user's approval first), 4.8 Activity, 4.9 Knowledge, Notebook, Work Log, Todo, 4.10 Review, 4.11 Meetings (AF3) | no `missing` row in the parity table for the step; each command has a test on a temporary home and calls the core function the app calls |
| 5 | Parity guarded: a test that every `built` row's command is in the help; the preview sheets show the equivalent `akit … --yes` with a copy button (only with wording the user approved) | the test passes; the copied command gives the same diff |

Step 2 as built (2026-12-13). The watcher also takes `~/.agents/skills`, `~/.claude/skills` and
the Meetings settings file. In `~/.akit` it skips, besides `index/` and `lab/`, the folders that
have their own watcher or change all the time (`cache/`, `backups/`, `local/knowledge/`,
`local/flows/`, `local/review/runs` and `repos`, `local/insights/`), but keeps `lab/settings.json`,
`lab/evals/verdicts/` and `local/knowledge/bases.json`; Pi's folder counts only for what its scan
reads, never `sessions/`, packages or sign-ins. Return to the app rescans when the last scan is
over 10 s old. New Skill… needed nothing: it checks the folder on every keystroke. Not followed
yet: the Knowledge screen's list of bases, Error Analysis edits made by `akit analysis`, a review
run `akit review` started while the Review screen is open (its runs folder is skipped; the list
follows the next scan), skills written straight into a project's `.agents/skills`.

## How a new feature complies

- A setting goes into a text file under `~/.akit/`, the brain, the knowledge base or the harness's
  file, never into UserDefaults; view state and consents are the only exceptions.
- The change is one AKitCore function (`plan` → `apply`, a backup, refusal when the file changed
  since the plan); the view or `AppModel` only calls it.
- An `akit` command calls the same function: a preview, `--yes` to write, `--json` when it reads
  (or `--json` refused).
- The command is described in `/akit` or `/akit-context` in the same commit, in the template and
  in the user's copy (`CLAUDE.md`, CLI skills).
- The screen notices the file changing outside the app (the watcher or the scan) and shows it.
- The feature's rows are in the parity table above.
- A person-only change is marked so in the command's help and in the skill; a consent or a
  secret gets no command.

## Not doing

- The app runs `akit` as a subprocess instead of the core functions: the functions are shared
  already, and a subprocess adds text parsing, delay and a second path for errors.
- An agent behind every click: cost, delay and nondeterminism for simple switches. The goal is
  that an agent *can* do the same thing the same way.
- One new `~/.akit/settings.json` for everything instead of `AKitConfig` plus `LabSettings`:
  `LabSettings` is read by the app and the command already and has the merge pattern; moving every
  field breaks existing commands. Can be revisited after step 3.
- The command keeps reading the app's UserDefaults (`dev.ussov.akit`) for the project folders:
  an agent can't read or change a plist as text, and another `$HOME` (tests, scripts) behaves
  differently. Kept for one release only, as a fallback.
- The skill's command reference generated from the help text: the skills say when to use a
  command, which the help doesn't. The coverage test gives the same protection.
- Codex and OpenCode; features beyond parity; rewriting screens.
