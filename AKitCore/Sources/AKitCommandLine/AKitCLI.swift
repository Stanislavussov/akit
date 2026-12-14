import AKitBrain
import AKitDoctor
import AKitErrorAnalysis
import AKitFoundation
import AKitInsights
import AKitKnowledge
import AKitMCP
import AKitProjectSetup
import Foundation

/// The `akit` command: the brain and project setup for agents and terminals. Same rules
/// as the app: checks before writing, backups, the Trash for removals, answers in the brain
/// (or, on a work Mac, in a local folder that never reaches the brain).
public enum AKitCLI {
    public static let usage = """
        akit — harness layers from your brain repo (~/.akit/registry)

        Setup (a new Mac; asks a few questions, Enter takes the default):
          akit setup [--repo REPO] [--yes] [--skip-home]
                                          Get your brain (clone REPO, or $AKIT_BRAIN_REPO) or create
                                          one, remember the projects folder, put core into ~,
                                          set up session capture (akit insights install)

        Brain:
          akit init                       Create a brain: core layer with /akit and /akit-context, git repo
          akit check                      Read every layer and skill; list problems (exit 1 if any)
          akit layers [--json]            Layers with their fields, skills and files
          akit skills                     Skills in the brain
          akit skills builtin [NAME…] [--mode auto|manual] [--json] [--yes]
                                          AKit's own skills (akit, akit-context) in this brain:
                                          missing, outdated or not in core. --yes adds or updates
                                          them (one brain commit); then akit apply --home
          akit import skills [NAME…|--all] [--from DIR] [--layer LAYER] [--mode auto|manual] [--json] [--yes]
                                          Copy skills (from ~/.agents/skills by default) into the
                                          brain and list them in a layer (core, manual); one commit
          akit layer new NAME [--description TEXT] [--requires LAYER[,LAYER…]] [--yes]
          akit layer skill add LAYER SKILL… --mode auto|manual [--yes]
                                          Make an empty layer; list brain skills in a layer (committed)

        Installed skills, on or off per harness (the harness's own setting; the skill's files stay):
          akit skills state [NAME] [--json]
                                          Each skill Claude Code or Pi sees, with its state in each
          akit skills set NAME --harness claude|pi --state on|name-only|manual|off [--project PATH] [--yes]
                                          Claude Code: skillOverrides in ~/.claude/settings.json, by
                                          name (manual = user-invocable-only: only /NAME runs it;
                                          plugin skills have no switch). Pi: an entry in the skills
                                          list of ~/.pi/agent/settings.json (a project skill: the
                                          project's .pi/settings.json), on or off only. Shows the
                                          change; --yes writes it after a backup, only that entry,
                                          and refuses if the file changed meanwhile. --project picks
                                          a project's copy of the skill
          akit skills mode [--project PATH] [--json]
                                          Skill modes in this folder's project (Pi): each skill Pi loads
                                          here with its mode (Auto, Manual, Off), from the project's
                                          entry or its SKILL.md, and whose it is (yours, project,
                                          package); my-NAME: your skill the project's NAME hides
          akit skills mode NAME auto|manual|off [--project PATH] [--yes] [--json]
                                          Set NAME's mode for the project (its git origin, so every
                                          checkout and worktree): ~/.akit/local/skill-modes.json, never
                                          a file in the repository. Auto: listed to the model; Manual:
                                          only /skill:NAME; Off: left out, /skill:NAME refused. Shows the
                                          change; --yes writes it after a backup
          akit skills mode NAME --reset | --reset-project [--project PATH] [--yes] [--json]
                                          Take NAME's entry out (its SKILL.md decides again), or every
                                          entry of the project
          akit skills mode NAME auto|manual --global [--yes]
                                          The skill everywhere: its SKILL.md (Model invocation; a copy
                                          AKit rendered changes in its layer). Off everywhere is akit
                                          skills set NAME --harness pi --state off
          akit skills extension install|status|uninstall [--yes] [--json]
                                          The Pi extension that applies skill modes
                                          (~/.pi/agent/extensions/akit-skill-modes.ts); install shows
                                          the file first, uninstall moves it to the Trash (the modes
                                          file stays)
          akit skills resolve --harness pi --cwd DIR --json
                                          For the extension: the skills Pi loaded on stdin, the
                                          project's modes and renames as JSON. Reads only
          akit skills port SKILL [--to global|project PATH] [--model HARNESS[:MODEL]] [--no-model] [--json] [--yes]
                                          Port a Claude Code skill to Pi and check it (pass, warnings,
                                          fail); --yes installs it. --check-only PATH checks a Pi skill.
                                          akit skills port --help for details
          akit sync                       Import sessions, publish this Mac's usage summaries, pull the
                                          other Macs' brain commits, push this one's

        Projects (PROJECT is a folder; default: the current one):
          akit answers [PROJECT]          Saved answers for the project (JSON)
          akit plan [PROJECT] [ANSWERS] [--json]
                                          What would change, with diffs (exit 1 if it can't apply)
          akit apply [PROJECT] [ANSWERS] [--include PATH]... [--exclude PATH]... [--include-unmanaged]
                                          Write it: backup first, removals to the Trash, answers
                                          saved in the brain (work Mac: locally). Files AKit didn't write, or edited
                                          by hand since, are skipped unless --include PATH
                                          (--include-unmanaged: every file AKit didn't write).
                                          AGENTS.md, CLAUDE.md and other layer templates follow
                                          the layers until the project edits them; after that a
                                          newer layer version is taken only with --include PATH.
                                          .mcp.json and .claude/settings.json are merged key by
                                          key: the project's keys stay, a key the project removed
                                          isn't added back, env/headers values are shown masked.

        MCP servers, off without deleting them (the harness's own setting; On removes exactly that):
          akit mcp state [NAME] [--json]  Each server Claude Code or Pi uses, with its state in each (with
                                          NAME: the folders it is off in), and the claude.ai connectors.
                                          --json adds Pi's exposure, the variables each needs (names, and
                                          whether AKit's Keychain has each; never a value), the last check
          akit mcp set NAME --harness claude|pi --off everywhere [--yes]
                                          Claude Code: mcp__NAME in permissions.deny of
                                          ~/.claude/settings.json (its tools leave the context; the
                                          server still starts). Pi: enabled: false in ~/.pi/agent/mcp.json
          akit mcp set NAME --harness claude|pi --off project --project PATH... [--yes]
                                          Claude Code: NAME in disabledMcpServers of the project's entry in
                                          ~/.claude.json, keyed by its git root (one entry covers every
                                          worktree). Pi: enabled: false in .pi/mcp.json of the project and
                                          each git worktree, kept out of git by AKit's MCP block in
                                          .git/info/exclude; later worktrees get it too (akit worktrees
                                          sync, the app's refresh), except where git tracks the file
          akit mcp set NAME --harness claude|pi --on [--project PATH...] [--include-unmanaged] [--yes]
                                          Back on: in those projects, or everywhere and in every folder.
                                          Removes only what AKit added; --include-unmanaged also removes
                                          entries made outside AKit (by /mcp or by hand)
          akit mcp set NAME --harness pi --exposure direct|deferred|codemode|hidden [--project PATH] [--yes]
                                          How Pi's model reaches the server's tools (mcp.md): direct is
                                          declared in every request, deferred only after tool_search
                                          finds a tool, codemode (the default) only from codemode
                                          scripts, hidden never. Written on the entry in
                                          ~/.pi/agent/mcp.json (or the project's own .pi/mcp.json)
          akit mcp connectors on|off [--yes]
                                          All claude.ai connectors: disableClaudeAiConnectors in
                                          ~/.claude/settings.json
                                          Each shows the change (only the changed entries); --yes writes
                                          it after a backup and refuses if those entries changed meanwhile.
          akit mcp check [NAME] [--harness claude|pi] [--project PATH]
                                          Does the server connect? Asks the harness (claude mcp get / list,
                                          pi mcp list --json) with your login shell's environment, in the
                                          server's project, or for a global server in --project or the
                                          home folder. Names missing variables; Pi also lists the tools.
                                          Exit 1 when a checked server doesn't connect (Off is fine)
          akit mcp approve NAME --project PATH [--yes]
                                          Claude Code's approval of the project's .mcp.json server NAME:
                                          the name in enabledMcpjsonServers of .claude/settings.local.json
                                          (only that key is shown; --yes writes it after a backup)
                                          Plugin servers have no switch: turn the plugin off with /plugin
          akit mcp login NAME --harness claude|pi [--project PATH] [--yes]
                                          The harness's OAuth sign-in for a server (the same as MCP
                                          Servers → Connection → Sign In…): shows the command; --yes
                                          runs claude/pi mcp login NAME in the folder (default ~) with
                                          your login shell's environment; the harness opens the browser
                                          and keeps the credentials, AKit never reads them

        Pi packages (Pi installs and removes them; AKit shows the pi command first, --yes runs it):
          akit pi packages [--json]       Every package in Pi's settings (global and projects), installed or not
          akit pi packages install [SOURCE] [--project PATH] [--yes]
                                          Without SOURCE: every missing one (pi update --extensions).
                                          SOURCE (npm:…, git:…, a path): pi install SOURCE, which also adds
                                          it to the settings (--project: the project's .pi/settings.json)
          akit pi packages remove SOURCE [--project PATH] [--yes]
                                          pi remove SOURCE: the package and its entry in the settings

        Worktrees (a local-only project's AKit files, linked into its other git worktrees):
          akit worktrees [PROJECT] [--json]
                                          Each worktree of the repository and the links it lacks
          akit worktrees sync [PROJECT]   Make the missing links (only where nothing is; never
                                          removes anything: Apply removes the links of the files it
                                          drops). PROJECT may be a worktree: its main checkout is
                                          used. For a tool's "after worktree created" hook

        Remove (shows what happens; add --yes to do it; folders go to the Trash, one commit each):
          akit remove layer NAME              refused while other layers require it; dropped from
                                              saved project answers (re-apply those projects)
          akit remove skill NAME              refused while a layer lists it
          akit remove skill NAME --from LAYER only from that layer's skills list
          akit remove skill NAME --everywhere [--library]
                                              every place a harness on this Mac loads it from:
                                              own copies to the Trash, brain layers and project
                                              answers that render it (committed, then only its
                                              files applied), projects on other Macs (answers).
                                              Kept, with what to do: copies git tracks, plugin,
                                              claude.ai and Pi package skills. --library also
                                              deletes skills/NAME from the brain (history stays)
          akit remove project [PROJECT|--home] [--keep-files]
                                              trashes the files AKit wrote there (not hand-edited
                                              ones), takes AKit's keys out of .mcp.json and
                                              .claude/settings.json, then forgets the project in
                                              the brain

        Move a global skill into the projects that use it (its description leaves every other session):
          akit move skill NAME --to PROJECT[,PROJECT…] [--mode auto|manual] [--local-only yes|no|auto]
                         [--keep-global] [--keep-own] [--yes]
                                          Through the brain: copies the skill into skills/NAME (no
                                          layer), adds it to each project's answers and applies
                                          only its files there (local only: hidden from git and
                                          linked into every git worktree, later ones too); then
                                          takes it out of the core layer and moves the home
                                          folder's copies to the Trash. Stops before any global
                                          change when a project fails. PROJECT: a folder or an id.
                                          --mode: default auto when the model called it (akit
                                          stats skill), else its mode now. --local-only auto: the
                                          project's choice, local only for a new project.
                                          --keep-global: core and the home folder keep it.
                                          --keep-own: a project with its own copy keeps it.
                                          Shows the plan; --yes does it
          akit move skill NAME --to-global [--from PROJECT[,PROJECT…]] [--mode auto|manual] [--yes]
                                          The reverse: into the core layer (layer.yaml diff,
                                          committed), then the home folder's Apply, then out of
                                          each project's answers with its Apply (its copy to the
                                          Trash, worktree links removed); a project's own copy
                                          (not in git) is imported into the brain first and goes
                                          to the Trash last. Default --from: every project whose
                                          answers list it. Stops at the first failure and says
                                          where the skill is

        Home (the core layer into ~, for every harness on this Mac):
          akit plan --home  /  akit apply --home [--include-unmanaged]

        Sessions (a local index in ~/.akit/index; never in the brain, works without one):
          akit sessions import [--json] [--quiet]
                                          Read new Claude Code and Pi session lines into the index:
                                          counts, sizes and skill use, never message text; then bind
                                          sessions to projects (hook, folder, git worktrees, siblings)
          akit stats [--project ID|PATH | --all] [--days N | --from DAY [--to DAY]] [--top N] [--details] [--unused]
                     [--bindings LIST] [--json]
                                          Every listed skill: its owner (layer, plugin, hand-installed,
                                          built-in), ≈ tokens and ≈ context space (tokens × requests),
                                          sessions and days listed, calls by the model and the user,
                                          the last call. Default: all sessions on this Mac, last 30
                                          days, top 10 (all with --details). --unused: only skills
                                          with no call made in the window (by the model or the user,
                                          in any session of the scope). --project: the sessions bound
                                          to it at LIST (default exact,high,medium). --from/--to: whole
                                          days (YYYY-MM-DD, --to default today) instead of the last N;
                                          calls after the last day don't count. Imports new lines first
          akit stats tools [--project ID|PATH | --all] [--days N | --from DAY [--to DAY]] [--top N] [--details] [--unused]
                           [--bindings LIST] [--json]
                                          MCP servers and tools (built-in, extension, MCP) the sessions
                                          had available, with the calls made in the window and the last
                                          call; unused ones (no call made in the window) first.
                                          Availability comes from the tool lists Claude Code and Pi 1.0+
                                          record; built-in tools count only in sessions with the full
                                          list. Default: last 30 days, top 10 tools (all with --details,
                                          which also names each server's unused tools). --unused: only
                                          unused ones. --from/--to: as for akit stats
          akit stats skill NAME [--days N] [--bindings LIST] [--json]
                                          Where one skill is called: per project on this Mac (calls by
                                          the model, Pi's included, and by the user; sessions; the last
                                          call), sessions bound to no project, and the other Macs'
                                          project summaries in the brain. Default: last 30 days
          akit stats listing [--project ID|PATH] [--days N | --from DAY [--to DAY]] [--bindings LIST] [--json]
                                          Claude Code's skill listing per session against its budget
                                          (context window × 4 or 3 characters per token by model ×
                                          skillListingBudgetFraction, default 1%; SLASH_COMMAND_TOOL_CHAR_BUDGET
                                          wins), the share over budget, and the fraction that would keep
                                          every description, before and after the recommendations
          akit stats loops [--project ID|PATH | --all] [--days N | --from DAY [--to DAY]] [--bindings LIST] [--json]
                                          Stuck loops in Pi sessions: the user asked the same thing 3+
                                          times in a row and the agent answered almost the same, by
                                          model and thinking level, with when to raise thinking or
                                          switch the model. Default: last 30 days
          akit corrections [--days N] [--project ID|PATH] [--json]
                                          Sessions where you corrected the agent (interrupt, pushback,
                                          refused tool call, bad rating), by project and harness.
                                          Default: last 14 days. No model call
          akit corrections find [--days N] [--project ID|PATH] [--model M] [--thinking T] [--show | --yes] [--json]
                                          Find Pattern: what you correct again and again, as up to 3
                                          rules. Prints how much would be sent (--show: the text); --yes makes the one model
                                          call (Pi, GPT-6 Luna by default, ≤ ≈ 15k tokens)
          akit corrections apply ID [--to global|PROJECT] [--yes]
                                          Put a pattern's rule under "## Rules from corrections" in
                                          Global Instructions or a project's instruction file (diff
                                          first, backup) and mark it for the verdict
          akit corrections dismiss ID     Don't show the pattern again
          akit corrections rules [--json] Applied rules with their verdict: fewer, no change or more
                                          corrections after the rule (after 10 sessions)
          akit corrections remove ID [--yes]
                                          Take a rule out again (diff first, backup)
          akit stats bindings [--days N] [--bindings LIST] [--json]
                                          How sessions are bound to projects: per method and
                                          confidence, the last N (30) days' share bound in LIST (default
                                          exact,high,medium; add low for unconfirmed siblings), a
                                          sample of unbound folders and suggested path templates.
                                          Orca and herdr worktrees are built in; add others to
                                          ~/.akit/insights.json: {"pathTemplates": ["~/.tool/trees/{repo}/*"]}
          akit stats changes [--project ID|PATH | --all] [--json]
                                          First-request context (recorded tokens) 14 days before and
                                          after each akit apply and mark, with the same harness version
                                          and model (5 sessions a side), and the skill listing's change;
                                          calibrates k (characters per token) for the ≈ sizes. A home
                                          apply or a mark counts every session, a project apply the
                                          project's. --project: that project's applies only
          akit stats mark "<note>" [--at DATE]
                                          Note a change made by hand (a plugin disabled, a setting) as a
                                          before/after anchor. DATE: 2026-09-26 or 2026-09-26T14:30 (local)
          akit stats --debug [--session ID] [--json]
                                          Per session (default: the latest 20): skills listed, skill
                                          calls by the model, the user and subagents, largest tool
                                          outputs, first-request context. Imports new lines first
          akit insights install [--only claude|pi|launchd] [--dry-run] [--yes]
                                          Capture sessions as they start: the akit Claude plugin (in
                                          the brain, installed by Claude Code), a Pi extension, and an
                                          hourly import (launchd; needs make install-cli). The plugin
                                          and the extension also bring the decisions button
                                          (/akit:decide; /decide and ⌥K in Pi).
                                          Shows every write and command; --yes does it
          akit insights status [--json]   Plugin versions (brain, installed, this akit), Pi extension,
                                          hourly import, last spool line, last import
          akit insights uninstall [--yes] Uninstall the plugin on this Mac, unload the hourly import;
                                          extension and agent to the Trash
          akit insights publish [--dry-run]
                                          Import, then commit this Mac's usage summaries to the brain
                                          (counts per day, last 120 days): insights/machines/<id>.json
                                          and projects/<project>/usage/<id>.json. A work Mac commits only
                                          insights/machines/<pseudonym>.json with brain skills' counts;
                                          its project summaries stay on it. akit sync does this too

        Recommendations (auto skills the model never calls; counts from this Mac and the other Macs' summaries):
          akit recommend [--project ID|PATH | --all] [--details] [--min-sessions N] [--min-days D] [--bindings LIST] [--json]
                                          Skills listed with their description in ≥ N (20) sessions on ≥ D (14)
                                          distinct days and never called by the model anywhere (other Macs,
                                          subagents, Pi), counted from their current description (and, in a
                                          project, from when their layer arrived there); sorted by ≈ context space. A layer skill gets a patch
                                          (mode: manual), anything else advice. A plugin is judged as a whole:
                                          disable it when the model called none of its skills, else at most
                                          one note on its unused ones. All sessions only: a global skill
                                          (core layer or hand-installed) whose every call in the last 30
                                          days is in one project, none in unbound sessions, and that is
                                          listed with its description in ≥ N sessions outside it, gets
                                          "only used in PROJECT" with its akit move skill line.
                                          Imports new lines first
          akit recommend apply ID [--yes] Show the layer.yaml patch; --yes commits it in the brain. Then run
                                          akit plan/apply in the projects using the layer
          akit recommend dismiss ID [--yes]
                                          Layer skill: keep_auto: true in its layer.yaml (committed). Advice:
                                          hidden until its ≈ context space doubles

        Lab (measure agent sessions; ~/.akit/lab, never in the brain):
          akit lab analyze SESSION        Calls, fresh tokens, context rent, friction and commits of one
                                          Claude Code session. akit lab --help lists the rest
          akit analysis notes [SESSION]   Error analysis: a reviewed session's outcome, verified notes
                                          and advice. akit analysis --help lists the rest
          akit reports [--days N | --from WHEN --to WHEN] [--json]
                                          Agent reports: the sections Pi writes at the end of each task
                                          (Agent decisions, Autonomy improvements, Unknown unknowns) from
                                          every session of a period; summarize --yes writes one report by a
                                          model. akit reports --help lists the rest

        Review (AI review of GitLab merge requests; ~/.akit/local/review, never in the brain):
          akit review MR-URL [--wi N] [--scenario S]
                                          Gather the context, run the review passes, plan the drafts.
                                          akit review --help lists the rest

        Knowledge base (notes and maps of your systems; a folder per world, git without a remote):
          akit kb areas | notes [AREA] | maps [AREA] | relations NOTE | kinds | area AREA
                | search QUERY | show NOTE | index | neighbors NOTE | context [FOLDER] [--json] [--base PATH|WORLD]
                                          What the base holds, search in it, and the card of a project's focus area. akit kb --help lists the rest, with
                                          the commands for a person only
          akit notebook tabs | show TAB [--open] | add TAB TEXT [--task] [--today] | done TAB TEXT [--json] [--base PATH|WORLD]
                                          The notebook of plans and to-dos in the base (one tab per Markdown file). An agent
                                          runs add and done only when the user asked. akit notebook --help lists the rest
          akit worklog add TEXT [--kind KIND] | show [DAY] [--days N] | kinds [--json] [--base PATH|WORLD]
                                          The work log: what you did, a line at a time, with the day and time added
                                          for you; one file per day. akit worklog --help lists the rest

        Flows (multi-step runs for Pi; Pi runs them with /flow, AKit writes and checks the files):
          akit flow list | show NAME | check [NAME] | schema [--project PATH] [--json]
                                          The flows in .pi/flows and ~/.pi/agent/flows, a flow's steps, the
                                          check before Apply (exit 1 on an error), the flow file's JSON Schema.
                                          akit flow --help lists the rest

        Translate (model-written output in another language; the original stays):
          akit translate --to LANG FILE|-|--notes SESSION|--lab-run ID|--review RUN
                                          One call with the translation model, cached next to the
                                          output. akit translate --help lists the rest

        Instructions (AGENTS.md, CLAUDE.md):
          akit instructions remove FILE (--line N | --section HEADING) [--yes]
                                          Take one section out of an instruction file (Remove This
                                          Copy… on the Instructions screen): shows the diff; --yes
                                          writes it after a backup, refused if the file changed.
                                          Never AKit's core block or a file AKit renders
          akit instructions global [--json]
                                          The global instructions: the core layer's AGENTS.md text
                                          (the brain is its source), and per global file (Claude
                                          Code's, Pi's) whether AKit's block has it, other tools'
                                          blocks and the user's own sections
          akit instructions global set FILE|- [--yes]
                                          New global text from FILE (or stdin): shows the diff of
                                          the core text; --yes commits it to the brain, then writes
                                          the block into each global file (backup first)
          akit instructions seen [--days N] [--json]
                                          The instruction files the recorded sessions (Claude
                                          Code, Pi) really loaded in the last N days (30): the
                                          global ones and each project's, and a global file AKit
                                          doesn't look at (Pi's folder from PI_CODING_AGENT_DIR)
          akit instructions analyze [--part size|review|sessions] [--days N]
                                  [--agent claude-code|pi --model M [--effort E]] [--json]
                                          Analyze the global instructions: size (each section's
                                          tokens × the recorded requests, repeats in projects; no
                                          model), review (a model reads the text) or sessions (a
                                          model matches your corrections in recorded sessions to
                                          the rules). review and sessions need --agent and --model;
                                          the call goes through the send policy and shows in Lab →
                                          Sends. Findings are kept in ~/.akit/lab/analysis
          akit instructions [FOLDER] [--harness claude|pi|codex|opencode] [--global] [--json]
                                          The instruction files each harness loads for a session in
                                          FOLDER (default: here), in the order the model gets them,
                                          with sizes, the files it skips with the reason, and
                                          sections it gets twice (twice) or in two versions (differs)

        This Mac (~/.akit/machine.json, never in the brain):
          akit attention [--all] [--json] What needs you now, from every screen: failed runs, code
                                          reviews and evals ready to read, MCP servers that don't
                                          connect, inbox proposals; each with an akit:// link that
                                          opens its place in AKit (the Attention screen). Reads only
          akit doctor [--json]            What AKit sees on this Mac and what is wrong (lines with !,
                                          each with what to do). Only reads, never shows a secret.
                                          Run it first when AKit doesn't behave
          akit doctor pi [--live] [--json]
                                          Pi's setup, like claude doctor: install, settings,
                                          environment, MCP servers, packages and extensions,
                                          skills, context size, keybindings (exit 1 on a problem).
                                          --live also connects to the MCP servers (pi mcp list)
                                          and checks the default provider's sign-in
          akit machine                    Show whether this is a personal or a work Mac
          akit machine work [--name NAME] Work Mac: answers and locks of projects stay in
                                          ~/.akit/local/projects, nothing about them reaches the
                                          brain. NAME replaces the host name (default: work)
          akit machine personal           Back to keeping answers in the brain
          akit config [--json]            The brain folder, the project folders and the knowledge
                                          backup, the same for the app and the command
                                          (~/.akit/config.json)
          akit config set brain DIR | project-roots DIR [DIR…] | backup on|off [--yes]
          akit config reset brain|project-roots [--yes]
                                          Change them; without --yes only shown (akit config --help)

        ANSWERS (start from the saved answers, or empty):
          --layers a,b          Layers to use (replaces the list)
          --set field=value     A field value; bool: true/false, multi: a,b (repeatable)
          --unset field         Remove a value
          --targets claude,pi   Harnesses (default: saved, else the installed ones)
          --local-only yes|no|auto
                                Keep AKit's files out of git (a block in .git/info/exclude,
                                links in the repo's worktrees). auto: a work Mac yes, else no
          --answers FILE        Answers JSON ({"layers":[],"values":{},"targets":[]}) instead

        Options:
          --brain DIR           Brain folder (default: akit config's brain, else ~/.akit/registry)
          AKIT_PROJECTS_ROOT    The one projects folder for this run, the base of the ids of
                                projects without a git remote (default: akit config's
                                project-roots, else ~/Projects)
          --help
        """

    struct Failure: Error {
        let message: String
    }

    /// Runs one command. `out`/`err` receive text; returns the exit code. `projectRoots`: the
    /// folders searched for projects (`AKitConfig.projectRoots`), first `projectsRoot`, the base
    /// of `local/…` project ids; without them, `projectsRoot` alone.
    public static func run(_ arguments: [String], env: HarnessEnvironment, cwd: URL, projectsRoot: URL? = nil,
                           projectRoots: [URL]? = nil, hostName: String = HostName.current,
                           installedTargets: [String] = [], out: (String) -> Void, err: (String) -> Void,
                           trash: (URL) throws -> URL? = Trash.move,
                           ask: ((String) -> String?)? = nil, preferences: Onboarding.Preferences? = nil,
                           input: () -> Data = { Data() }, runner: CommandRunner? = nil,
                           hardwareHash: () -> String? = MachineProfile.currentHardwareHash,
                           secrets: any SecretStore = KeychainSecretStore()) async -> Int32 {
        // Hidden; the akit binary runs it before everything else (main.swift). Silent, exit 0.
        if arguments.first == "record-session" {
            RecordSession.run(harness: RecordSession.harness(in: arguments), stdin: input(), env: env)
            return 0
        }
        // Run by the Pi extension; the akit binary also runs it first (main.swift).
        if arguments.first == "rate" {
            do {
                try RateRun.run(arguments: Array(arguments.dropFirst()), stdin: input(), env: env)
                return 0
            } catch {
                err("akit rate: \(error.message)")
                return 1
            }
        }
        // Run by the Pi extension after each run; the akit binary also runs it first (main.swift).
        if arguments.first == "loop-check" {
            do {
                out(try LoopCheck.run(arguments: Array(arguments.dropFirst()), stdin: input()).json)
                return 0
            } catch {
                err("akit loop-check: \(error.message)")
                return 1
            }
        }
        // Run by the compaction hooks; the akit binary also runs them first (main.swift).
        if let command = arguments.first, command == "compact-save" || command == "compact-note" {
            do {
                out(try CompactLink.run(save: command == "compact-save", arguments: Array(arguments.dropFirst()), stdin: input(), env: env))
                return 0
            } catch {
                err("akit \(command): \(error.message)")
                return 1
            }
        }
        let projectsRoot = projectsRoot ?? projectRoots?.first ?? env.homeDirectory.appending(path: "Projects")
        let projectRoots = projectRoots ?? [projectsRoot]
        // Run by the Pi skill modes extension before each run; the akit binary also runs it first (main.swift).
        if arguments.first == "skills", arguments.dropFirst().first == "resolve" {
            return skillsResolve(Array(arguments.dropFirst(2)), env: env, projectsRoot: projectsRoot, input: input, out: out, err: err)
        }
        do {
            if arguments.first == "config" {
                return try config(Array(arguments.dropFirst()), env: env, cwd: cwd, projectRoots: projectRoots, out: out)
            }
            if arguments.first == "import" {
                return try await importSkills(Array(arguments.dropFirst()), env: env, cwd: cwd, out: out)
            }
            if arguments.first == "layer" {
                return try await layerCommand(Array(arguments.dropFirst()), env: env, cwd: cwd, out: out)
            }
            // Lab has its own options (--repo, --json, …); none of the brain's apply.
            if arguments.first == "lab" {
                return try await lab(Array(arguments.dropFirst()), env: env, cwd: cwd, out: out, err: err, trash: trash)
            }
            if arguments.first == "review" {
                return try await self.review(Array(arguments.dropFirst()), env: env, cwd: cwd, out: out, err: err, input: input, trash: trash)
            }
            if arguments.first == "kb" {
                return try await knowledge(Array(arguments.dropFirst()), env: env, cwd: cwd, projectsRoot: projectsRoot, out: out, trash: trash,
                                            input: input)
            }
            if arguments.first == "attention" {
                return try attention(Array(arguments.dropFirst()), env: env, cwd: cwd, projectRoots: projectRoots, out: out)
            }
            if arguments.first == "flow" {
                return try await flow(Array(arguments.dropFirst()), env: env, cwd: cwd, out: out, input: input)
            }
            if arguments.first == "notebook" {
                return try await notebook(Array(arguments.dropFirst()), env: env, cwd: cwd, projectsRoot: projectsRoot, out: out)
            }
            if arguments.first == "worklog" {
                return try await worklog(Array(arguments.dropFirst()), env: env, cwd: cwd, projectsRoot: projectsRoot, out: out)
            }
            if arguments.first == "reports" {
                return try await reports(Array(arguments.dropFirst()), env: env, out: out)
            }
            if arguments.first == "translate" {
                return try await translate(Array(arguments.dropFirst()), env: env, cwd: cwd, out: out, input: input)
            }
            if arguments.first == "analysis" {
                return try await analysis(Array(arguments.dropFirst()), env: env, cwd: cwd, projectsRoot: projectsRoot, out: out, err: err,
                                          trash: trash)
            }
            var args = Arguments(arguments)
            if args.flag("--help") || args.flag("-h") || args.isEmpty {
                out(usage)
                return 0
            }
            // Options first, so their values are never taken for the command or the project.
            let options = Options(brain: args.value("--brain"), json: args.flag("--json"), answersFile: args.value("--answers"),
                                  layers: args.value("--layers"), targets: args.value("--targets"),
                                  set: args.values("--set"), unset: args.values("--unset"),
                                  include: args.values("--include"), exclude: args.values("--exclude"),
                                  home: args.flag("--home"), includeUnmanaged: args.flag("--include-unmanaged"),
                                  yes: args.flag("--yes"), keepFiles: args.flag("--keep-files"), from: args.value("--from"),
                                  repo: args.value("--repo"), skipHome: args.flag("--skip-home"), name: args.value("--name"),
                                  localOnly: args.value("--local-only"))
            let command = args.positional()
            if command == "sessions" {
                try refuseProjectOptions(options, command: "sessions")
                return try await sessions(&args, options: options, env: env, projectsRoot: projectsRoot, out: out)
            }
            if command == "stats" {
                // `--from` is the first day of a date range here (see `stats`).
                var checked = options
                checked.from = nil
                try refuseProjectOptions(checked, command: "stats")
                return try await stats(&args, options: options, env: env, cwd: cwd,
                                       projectsRoot: projectsRoot, projectRoots: projectRoots, hostName: hostName, hardwareHash: hardwareHash,
                                       runner: runner, out: out, err: err)
            }
            if command == "insights" {
                try refuseProjectOptions(options, command: "insights")
                try refuse([(options.json && args.peek != "status", "--json")], command: ["insights", args.peek].compactMap { $0 }.joined(separator: " "))
                return try await insights(&args, options: options, env: env, cwd: cwd,
                                          projectsRoot: projectsRoot, hostName: hostName,
                                          hardwareHash: hardwareHash, out: out, err: err, trash: trash, runner: runner)
            }
            if command == "recommend" {
                try refuseProjectOptions(options, command: "recommend")
                return try await recommend(&args, options: options, env: env, cwd: cwd,
                                           projectsRoot: projectsRoot, projectRoots: projectRoots, hostName: hostName, hardwareHash: hardwareHash,
                                           runner: runner, out: out, err: err)
            }
            if command == "doctor" {
                var checked = options
                checked.json = false
                try refuseProjectOptions(checked, command: "doctor")
                if args.peek == "pi" {
                    _ = args.positional()
                    let live = args.flag("--live")
                    try args.finish()
                    let report = await PiDoctor.check(env: env, live: live)
                    if options.json {
                        let encoder = JSONEncoder()
                        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
                        out(SecretFilter.masked(String(decoding: try encoder.encode(report), as: UTF8.self)))
                    } else {
                        out(report.text)
                    }
                    return report.problems > 0 ? 1 : 0
                }
                try args.finish()
                let input = Doctor.Input(env: env, brainRoot: try brainRoot(options, cwd: cwd, env: env), projectRoots: projectRoots)
                out(options.json ? encode(await Doctor.structured(input)) : await Doctor.report(input))
                return 0
            }
            if command == "pi" {
                try refuseProjectOptions(options, command: "pi")
                return try await pi(&args, yes: options.yes, json: options.json, env: env, cwd: cwd, projectRoots: projectRoots, out: out)
            }
            if command == "instructions" {
                try refuseProjectOptions(options, command: "instructions")
                if args.peek == "remove" {
                    _ = args.positional()
                    try refuse([(options.json, "--json")], command: "instructions remove")
                    // Files AKit rendered from the brain change there, not here (InstructionEdit).
                    let context = await skillContext(brainRoot: try brainRoot(options, cwd: cwd, env: env), env: env, projectsRoot: projectsRoot, projectRoots: projectRoots,
                                                     hostName: hostName, installedTargets: installedTargets)
                    let rendered = InstructionEdit.renderedFiles(projects: context.projectFolders, store: context.store)
                    return try instructionsRemove(&args, yes: options.yes, rendered: rendered, env: env, cwd: cwd, out: out)
                }
                if args.peek == "analyze" {
                    _ = args.positional()
                    return try await instructionsAnalyze(&args, json: options.json, env: env, projectsRoot: projectsRoot, out: out)
                }
                if args.peek == "seen" {
                    _ = args.positional()
                    return try instructionsSeen(&args, json: options.json, env: env, out: out)
                }
                if args.peek == "global" {
                    _ = args.positional()
                    let root = try brainRoot(options, cwd: cwd, env: env)
                    guard let brain = Brain.load(from: root) else { throw Failure(message: "No brain at \(root.path). Create one with akit init.") }
                    let context = await skillContext(brainRoot: root, env: env, projectsRoot: projectsRoot, projectRoots: projectRoots,
                                                     hostName: hostName, installedTargets: installedTargets)
                    return try await instructionsGlobal(&args, json: options.json, yes: options.yes, brain: brain, context: context,
                                                        env: env, cwd: cwd, input: input, out: out)
                }
                return try instructions(&args, json: options.json, env: env, cwd: cwd, out: out)
            }
            if command == "corrections" {
                try refuseProjectOptions(options, command: "corrections")
                return try await corrections(&args, options: options, env: env, cwd: cwd, projectsRoot: projectsRoot, projectRoots: projectRoots, hostName: hostName,
                                             installedTargets: installedTargets, out: out)
            }
            if command == "worktrees" {
                try refuseProjectOptions(options, command: "worktrees")
                let first = args.positional()
                let sync = first == "sync"
                let folder = resolve((sync ? args.positional() : first) ?? ".", cwd: cwd, env: env)
                try args.finish()
                try refuse([(sync && options.json, "--json")], command: "worktrees sync")
                return try worktrees(sync: sync, json: options.json, folder: folder, env: env, out: out, err: err)
            }
            if command == "skills", args.peek == "builtin" {
                try refuseProjectOptions(options, command: "skills builtin")
                _ = args.positional()
                return try await builtInSkills(&args, json: options.json, yes: options.yes,
                                               brainRoot: try brainRoot(options, cwd: cwd, env: env), env: env, out: out)
            }
            // Port to Pi: a Claude Code skill rewritten and checked; no brain needed.
            if command == "skills", args.peek == "port" {
                try refuseProjectOptions(options, command: "skills port")
                _ = args.positional()
                return try await skillPort(&args, json: options.json, yes: options.yes, env: env, cwd: cwd, projectRoots: projectRoots,
                                           out: out, trash: trash)
            }
            // Skill modes per project (skill-modes.md): no brain needed, except --global for a rendered copy.
            if command == "skills", let subcommand = args.peek, subcommand == "mode" || subcommand == "extension" {
                try refuseProjectOptions(options, command: "skills \(subcommand)")
                _ = args.positional()
                if subcommand == "extension" {
                    return try skillModesExtension(&args, json: options.json, yes: options.yes, env: env, out: out, trash: trash)
                }
                return try await withoutActuallyEscaping(trash) { trash in
                    try await skillModes(&args, json: options.json, yes: options.yes, brainRoot: try brainRoot(options, cwd: cwd, env: env), env: env,
                                         cwd: cwd, projectsRoot: projectsRoot, projectRoots: projectRoots, hostName: hostName, installedTargets: installedTargets,
                                         out: out, trash: trash)
                }
            }
            // Installed skills, switched per harness: no brain needed.
            if command == "skills", let subcommand = args.peek, subcommand == "state" || subcommand == "set" {
                try refuseProjectOptions(options, command: "skills \(subcommand)")
                _ = args.positional()
                return try skillSwitches(subcommand, &args, yes: options.yes, json: options.json, env: env, cwd: cwd, projectRoots: projectRoots,
                                         out: out)
            }
            if command == "mcp" {
                var checked = options
                checked.includeUnmanaged = false
                try refuseProjectOptions(checked, command: "mcp")
                return try await mcp(&args, yes: options.yes, json: options.json, includeUnmanaged: options.includeUnmanaged, env: env, cwd: cwd,
                                     projectRoots: projectRoots, secrets: secrets, out: out, err: err)
            }
            if command == "move" {
                var checked = options
                checked.localOnly = nil
                checked.from = nil
                try refuseProjectOptions(checked, command: "move")
                if options.json { throw Failure(message: "--json doesn't go with akit move.") }
                let brainRoot = try brainRoot(options, cwd: cwd, env: env), hardware = hardwareHash()
                return try await withoutActuallyEscaping(trash) { trash in
                    try await move(&args, localOnly: options.localOnly, from: options.from, yes: options.yes, brainRoot: brainRoot, env: env, cwd: cwd,
                                   projectsRoot: projectsRoot, projectRoots: projectRoots, hostName: hostName, installedTargets: installedTargets, hardware: hardware,
                                   out: out, err: err, trash: trash)
                }
            }
            if command == "remove" {
                let everywhere = args.flag("--everywhere"), library = args.flag("--library")
                let kind = args.positional(), name = args.positional()
                try args.finish()
                if everywhere || library {
                    guard kind == "skill", let name, everywhere else {
                        throw Failure(message: "Use: akit remove skill NAME --everywhere [--library] [--yes]")
                    }
                    if options.from != nil || options.json { throw Failure(message: "--everywhere doesn't go with --from or --json.") }
                    let brainRoot = try brainRoot(options, cwd: cwd, env: env)
                    return try await withoutActuallyEscaping(trash) { trash in
                        try await removeEverywhere(name, library: library, yes: options.yes, brainRoot: brainRoot, env: env,
                                                   projectsRoot: projectsRoot, projectRoots: projectRoots, hostName: hostName, installedTargets: installedTargets,
                                                   out: out, err: err, trash: trash)
                    }
                }
                try refuse([(options.json, "--json")], command: "remove")
                return try await remove(kind: kind, name: name, options: options, env: env, cwd: cwd, projectsRoot: projectsRoot,
                                        hostName: hostName, installedTargets: installedTargets, out: out, trash: trash)
            }
            let projectArgument = args.positional()
            try args.finish()
            // agent-first.md: --json only where the output has a JSON form.
            if let command, ["machine", "setup", "init", "check", "skills", "sync", "apply"].contains(command) {
                try refuse([(options.json, "--json")], command: command)
            }
            let brainRoot = try brainRoot(options, cwd: cwd, env: env)
            if options.name != nil, command != "machine" { throw Failure(message: "--name only goes with akit machine.") }
            if command != "machine", let problem = MachineProfile.load(home: env.homeDirectory).problem { err("akit: \(problem)") }
            if command == "machine" {
                return try machine(projectArgument, options: options, brainRoot: brainRoot, env: env, hostName: hostName,
                                   hardware: hardwareHash(), out: out)
            }
            if command == "setup" {
                if projectArgument != nil { throw Failure(message: "akit setup takes no folder; use --brain DIR.") }
                let prefs = preferences ?? Onboarding.Preferences(projectsRoot: { nil }, setProjectsRoot: { _ in })
                let repo = options.repo ?? env.variables["AKIT_BRAIN_REPO"].flatMap { $0.isEmpty ? nil : $0 }
                let failure: String? = await withoutActuallyEscaping(out) { (say) async -> String? in
                    do {
                        try await Onboarding.run(.init(brainRepo: repo, skipHome: options.skipHome, cwd: cwd), root: brainRoot, env: env,
                                                 io: .init(ask: options.yes ? nil : ask, say: say), preferences: prefs,
                                                 hostName: hostName, installedTargets: installedTargets, trash: trash, runner: runner)
                        return nil
                    } catch {
                        return error.localizedDescription
                    }
                }
                if let failure { throw Failure(message: failure) }
                return 0
            }
            if command == "init" {
                if projectArgument != nil { throw Failure(message: "akit init takes no folder; use --brain DIR.") }
                do {
                    try await BrainSetup.create(at: brainRoot, env: env)
                } catch {
                    throw Failure(message: error.message)
                }
                out("""
                    Created a brain in \(brainRoot.path): the core layer with the /akit and /akit-context skills, committed.
                    Put core into this Mac's home folder: akit apply --home
                    To share it between Macs, push it to a private repo:
                      git -C \(brainRoot.path) remote add origin <url> && git -C \(brainRoot.path) push -u origin main
                    """)
                return 0
            }
            guard let brain = Brain.load(from: brainRoot) else {
                throw Failure(message: "No brain repo at \(brainRoot.path). Create it in AKit (Brain → Create Brain Repo) or pass --brain.")
            }

            switch command {
            case "check":
                return check(brain, out: out)
            case "layers":
                out(options.json ? try layersJSON(brain) : layersText(brain))
                return 0
            case "skills":
                out(brain.skills.map { "\($0.name)\t\($0.description)" }.joined(separator: "\n"))
                return 0
            case "sync":
                if projectArgument != nil { throw Failure(message: "akit sync takes no folder; use --brain DIR.") }
                // Import, publish this Mac's summaries, then pull and push (`InsightsSync`, as the app's Sync).
                // A publish that fails or is refused (work Mac) is only a warning: the pull and push still run.
                // First the text copy of the bases and meetings (`BrainBackup`, personal Macs only).
                let backup = await BrainBackup.run(env: env, brain: brain.root)
                if !backup.lines.isEmpty { out(backup.lines.joined(separator: "\n")) }
                let published = await InsightsSync.publish(env: env, brain: brain, projectsRoot: projectsRoot, hostName: hostName,
                                                           hardware: hardwareHash())
                if let problem = published.problem { err("akit: usage summaries not published: \(problem)") }
                if let outcome = published.outcome, !outcome.committed.isEmpty || !outcome.notes.isEmpty { out(publishText(outcome)) }
                let outcome: BrainSync.Outcome
                do {
                    outcome = try await BrainSync.sync(brain.root, env: env)
                } catch {
                    throw Failure(message: error.message)
                }
                let changed = await BrainSync.status(of: brain.root, env: env, fetch: false)?.changed ?? []
                out(syncText(outcome, changed: changed, brain: Brain.load(from: brain.root)))
                return 0
            case "answers", "plan", "apply":
                if options.home, projectArgument != nil { throw Failure(message: "--home and a project folder don't go together.") }
                let project = options.home ? env.homeDirectory : resolve(projectArgument ?? ".", cwd: cwd, env: env)
                guard FileManager.default.fileExists(atPath: project.path) else { throw Failure(message: "No folder at \(project.path).") }
                let store = ProjectStore.current(brain: brain.root, home: env.homeDirectory)
                let id = options.home ? homeID(hostName: hostName, env: env)
                    : await ProjectRecords.projectID(for: project, projectsRoot: projectsRoot, env: env)
                if command == "answers" {
                    let saved = ProjectRecords.savedAnswers(id: id, in: store)
                    out(saved.map(encode) ?? "No saved answers for \(id).")
                    return saved == nil ? 1 : 0
                }
                if options.home, options.layers != nil || options.answersFile != nil || options.localOnly != nil {
                    throw Failure(message: "The home folder always gets the core layer; --layers, --answers and --local-only don't apply.")
                }
                var answers = try readAnswers(options, id: id, brain: brain, store: store, cwd: cwd, env: env,
                                              installedTargets: installedTargets)
                if options.home {
                    guard brain.layers.contains(where: { $0.name == "core" }) else { throw Failure(message: "The brain has no core layer.") }
                    answers.layers = ["core"]
                }
                let include = Set(options.include), exclude = Set(options.exclude)
                let plan = ProjectSetup.plan(project: project, id: id, answers: answers, brain: brain, store: store, forHome: options.home,
                                             piAgentDirSetting: env.variables["PI_CODING_AGENT_DIR"], env: env)
                out(options.json ? planJSON(plan) : planText(plan))
                guard plan.canApply else { return 1 }
                guard command == "apply" else { return 0 }
                let skipped = Set(plan.changes.filter { change in
                    change.kind == .update && (change.editedSinceRender || (change.replacesUnmanaged && !options.includeUnmanaged))
                }.map(\.path)).subtracting(include).union(exclude)
                // The project's own files take the layers' version only when asked by path.
                let suggested = Set(plan.changes.filter { $0.kind == .suggest }.map(\.path))
                let own = Set(plan.changes.filter { $0.kind == .own }.map(\.path))
                let taken = suggested.union(own).intersection(include).subtracting(exclude)
                let outcome: ProjectSetup.Outcome
                do {
                    outcome = try await ProjectSetup.apply(plan, excluding: skipped, accepting: taken, brain: brain, home: env.homeDirectory, env: env, trash: trash)
                } catch {
                    throw Failure(message: error.message)
                }
                out(outcomeText(outcome, skipped: skipped.intersection(plan.changes.filter { $0.kind != .same && $0.kind != .own }.map(\.path))
                    .union(suggested.subtracting(taken)), plan: plan))
                return 0
            default:
                throw Failure(message: "Unknown command “\(command ?? "")”. Run akit --help.")
            }
        } catch let failure as Failure {
            err("akit: \(failure.message)")
            return 2
        } catch {
            err("akit: \(error.localizedDescription)")
            return 2
        }
    }

    // MARK: - Worktrees

    /// `akit worktrees [sync] [PROJECT]`: the status of each worktree, or a sync. A folder inside
    /// a checkout, or a linked worktree, stands for its main checkout.
    private static func worktrees(sync: Bool, json: Bool, folder: URL, env: HarnessEnvironment, out: (String) -> Void,
                                  err: (String) -> Void) throws -> Int32 {
        guard FileManager.default.fileExists(atPath: folder.path) else { throw Failure(message: "No folder at \(folder.path).") }
        guard let checkout = GitCheckout.containing(folder), let main = checkout.mainFolder else {
            throw Failure(message: "\(folder.path) is not in a git repository.")
        }
        if let problem = LocalOnly.problem(in: checkout.excludeFile) { throw Failure(message: problem) }
        guard let status = ProjectWorktrees.status(of: main, env: env) else {
            throw Failure(message: "\(main.path) is not the top of a git checkout.")
        }
        guard sync else {
            out(json ? worktreesJSON(status) : worktreesText(status))
            return 0
        }
        // Pi MCP servers turned off in this project reach new worktrees too (any project, local-only or not).
        let mcp = MCPProjectSwitch.syncWorktrees(only: main, env: env)
        let mcpLines = mcp.added.map { "MCP: \($0)" }
        for problem in mcp.problems { err("akit: MCP: \(problem)") }
        // Without AKit's block there are no units, and no link AKit could know as its own.
        guard LocalOnly.blockUnits(in: checkout.excludeFile) != nil else {
            out(([(mcpLines.isEmpty ? "Nothing to sync: " : "No links to sync: ") + "\(checkout.excludeFile.path) has no AKit block (the project is not local only, or not set up here)."] + mcpLines)
                .joined(separator: "\n"))
            return mcp.problems.isEmpty ? 0 : 1
        }
        let outcome = ProjectWorktrees.sync(main, env: env)
        var lines: [String] = mcpLines
        if !outcome.created.isEmpty { lines.append("Linked: \(outcome.created.joined(separator: ", "))") }
        if !outcome.removed.isEmpty { lines.append("Removed stale links: \(outcome.removed.joined(separator: ", "))") }
        if !outcome.conflicts.isEmpty { lines.append("Left alone (something else is there): \(outcome.conflicts.joined(separator: ", "))") }
        if lines.isEmpty {
            lines.append(status.worktrees.isEmpty ? "No other worktrees of \(status.main.path)." : "Nothing to do: every worktree has its links.")
        }
        out(lines.joined(separator: "\n"))
        for problem in outcome.problems { err("akit: \(problem)") }
        return outcome.problems.isEmpty && mcp.problems.isEmpty ? 0 : 1
    }

    static func worktreesText(_ status: ProjectWorktrees.Status) -> String {
        var lines = ["Main checkout \(status.main.path)"]
        lines.append(status.units.isEmpty ? "No AKit files to link (the project is not local only, or not set up here)."
                     : "AKit's files (local only): \(status.units.joined(separator: ", "))")
        if status.worktrees.isEmpty { lines.append("No other worktrees.") }
        for tree in status.worktrees {
            var parts: [String] = []
            let linked = tree.links.filter { $0.state == .linked }.count
            if linked > 0 { parts.append("\(linked) linked") }
            if !tree.lacks.isEmpty { parts.append("lacks \(tree.lacks.joined(separator: ", "))") }
            if !tree.stale.isEmpty { parts.append("stale \(tree.stale.joined(separator: ", "))") }
            if !tree.conflicts.isEmpty { parts.append("left alone (something else is there) \(tree.conflicts.joined(separator: ", "))") }
            lines.append("\(tree.needsSync ? "! " : "")Worktree \(tree.folder.path) (\(tree.branch ?? "detached")): \(parts.isEmpty ? "nothing to link" : parts.joined(separator: "; "))")
        }
        if status.needsSync { lines.append("Run akit worktrees sync to fix the lines marked !.") }
        return lines.joined(separator: "\n")
    }

    /// `akit worktrees --json`: what `worktreesText` shows, as data.
    static func worktreesJSON(_ status: ProjectWorktrees.Status) -> String {
        struct Tree: Encodable {
            let folder: String, branch: String?, linked: [String], lacks: [String], stale: [String], conflicts: [String], needsSync: Bool
        }
        struct Output: Encodable { let main: String, units: [String], worktrees: [Tree], needsSync: Bool }
        return encode(Output(main: status.main.path, units: status.units, worktrees: status.worktrees.map { tree in
            Tree(folder: tree.folder.path, branch: tree.branch, linked: tree.links.filter { $0.state == .linked }.map(\.path), lacks: tree.lacks,
                 stale: tree.stale, conflicts: tree.conflicts, needsSync: tree.needsSync)
        }, needsSync: status.needsSync))
    }

    // MARK: - Machine

    /// This Mac's home id: the machine name when set, else the host name.
    private static func homeID(hostName: String, env: HarnessEnvironment) -> String {
        ProjectRecords.homeID(hostName: hostName, machineName: MachineProfile.load(home: env.homeDirectory).homeName)
    }

    private static func machine(_ kind: String?, options: Options, brainRoot: URL, env: HarnessEnvironment, hostName: String,
                                hardware: String?, out: (String) -> Void) throws -> Int32 {
        let home = env.homeDirectory
        var profile = MachineProfile.load(home: home)
        guard let kind else {
            let store = ProjectStore.current(brain: brainRoot, home: home)
            let named = profile.name.map { " “\($0)”" } ?? ""
            var lines = [profile.isWork
                ? "Work Mac\(named). Answers and locks of projects stay in \(store.root.path); nothing about them goes into the brain."
                : "Personal Mac\(named). Answers and locks of projects are saved and committed in the brain under projects/."]
            if profile.isWork, let pseudonym = profile.pseudonym {
                lines.append("Its usage summaries go to the brain as \(pseudonym): counts of brain skills only.")
            }
            if let problem = profile.problem { lines.append(problem) }
            out(lines.joined(separator: "\n"))
            return 0
        }
        guard let chosen = MachineProfile.Kind(name: kind) else { throw Failure(message: "Use: akit machine [work [--name NAME] | personal]") }
        // A new name when given; switching kind drops the old one (work defaults to "work").
        let given = options.name.map { $0.trimmingCharacters(in: .whitespaces) }.flatMap { $0.isEmpty ? nil : $0 }
        let name = given ?? (chosen == profile.kind && profile.problem == nil ? profile.name : nil)
        profile = MachineProfile(kind: chosen, name: chosen == .work ? (name ?? "work") : name)
        do {
            out(try MachineProfile.change(to: profile, brain: brainRoot, home: home, hostName: hostName, hardware: hardware)
                .joined(separator: "\n"))
        } catch {
            throw Failure(message: "Couldn't save \(MachineProfile.file(home: home).path): \(error.localizedDescription)")
        }
        return 0
    }

    // MARK: - Brain

    static func syncText(_ outcome: BrainSync.Outcome, changed: [String], brain: Brain?) -> String {
        func commits(_ n: Int) -> String { "\(n) commit\(n == 1 ? "" : "s")" }
        var lines: [String] = []
        switch (outcome.pulled, outcome.pushed) {
        case (0, 0): lines.append("The brain is in sync with its remote.")
        case (let pulled, 0): lines.append("Pulled \(commits(pulled)).")
        case (0, let pushed): lines.append("Pushed \(commits(pushed)).")
        case (let pulled, let pushed): lines.append("Pulled \(commits(pulled)), pushed \(commits(pushed)).")
        }
        if outcome.changesCore(in: brain) { lines.append("The core layer changed: run akit apply --home to update this Mac's home folder.") }
        if !changed.isEmpty { lines.append("Not committed, so not synced: \(changed.joined(separator: ", "))") }
        return lines.joined(separator: "\n")
    }

    private static func check(_ brain: Brain, out: (String) -> Void) -> Int32 {
        var lines = ["Brain \(brain.root.path): \(brain.layers.count) layers, \(brain.skills.count) skills"]
        if brain.problems.isEmpty {
            lines.append("No problems.")
        } else {
            for problem in brain.problems {
                lines.append("- \(problem.layer.map { "layers/\($0): " } ?? "")\(problem.message)")
            }
        }
        out(lines.joined(separator: "\n"))
        return brain.problems.isEmpty ? 0 : 1
    }

    private static func layersText(_ brain: Brain) -> String {
        brain.layers.map { layer in
            var lines = ["\(layer.name)\(layer.description.isEmpty ? "" : " — \(layer.description)")"]
            if !layer.requires.isEmpty { lines.append("  requires: \(layer.requires.joined(separator: ", "))") }
            if !layer.conflicts.isEmpty { lines.append("  conflicts: \(layer.conflicts.joined(separator: ", "))") }
            for field in layer.fields {
                var line = "  field \(field.id) (\(field.kind.rawValue)\(field.required ? ", required" : "")): \(field.prompt)"
                if !field.options.isEmpty { line += " [\(field.options.joined(separator: ", "))]" }
                if let value = field.defaultValue { line += " default \(value.display)" }
                lines.append(line)
            }
            for skill in layer.skills {
                lines.append("  skill \(skill.name) \(skill.mode.rawValue)\(skill.keepAuto ? " (keep auto)" : "")\(skill.when.isEmpty ? "" : " when \(skill.when.map(\.description).joined(separator: " and "))")")
            }
            for file in layer.files {
                lines.append("  file \(file.template) → \(file.to)\(file.when.isEmpty ? "" : " when \(file.when.map(\.description).joined(separator: " and "))")")
            }
            return lines.joined(separator: "\n")
        }
        .joined(separator: "\n\n")
    }

    private struct LayerInfo: Encodable {
        struct Field: Encodable { let id, prompt, type: String; let required: Bool; let options: [String]; let `default`: FieldValue? }
        struct Skill: Encodable { let name, mode: String; let when: [String]; let keepAuto: Bool }
        struct File: Encodable { let template, to: String; let when: [String] }
        let name, description: String
        let requires, conflicts: [String]
        let fields: [Field]
        let skills: [Skill]
        let files: [File]
        let folder: String
        let problems: [String]
    }

    private static func layersJSON(_ brain: Brain) throws -> String {
        let infos = brain.layers.map { layer in
            LayerInfo(name: layer.name, description: layer.description, requires: layer.requires, conflicts: layer.conflicts,
                      fields: layer.fields.map { .init(id: $0.id, prompt: $0.prompt, type: $0.kind.rawValue, required: $0.required,
                                                       options: $0.options, default: $0.defaultValue) },
                      skills: layer.skills.map { .init(name: $0.name, mode: $0.mode.rawValue, when: $0.when.map(\.description),
                                                       keepAuto: $0.keepAuto) },
                      files: layer.files.map { .init(template: $0.template, to: $0.to, when: $0.when.map(\.description)) },
                      folder: layer.folder.path, problems: brain.problems(of: layer.name).map(\.message))
        }
        return encode(infos)
    }

    // MARK: - Session insights

    /// Options read before the command that only mean something for brain and project commands.
    private static func refuseProjectOptions(_ options: Options, command: String) throws {
        try refuse([
            (options.home, "--home"), (options.layers != nil, "--layers"), (options.from != nil, "--from"),
            (options.answersFile != nil, "--answers"), (options.targets != nil, "--targets"), (!options.set.isEmpty, "--set"),
            (!options.unset.isEmpty, "--unset"), (!options.include.isEmpty, "--include"), (!options.exclude.isEmpty, "--exclude"),
            (options.includeUnmanaged, "--include-unmanaged"), (options.keepFiles, "--keep-files"), (options.repo != nil, "--repo"),
            (options.skipHome, "--skip-home"), (options.name != nil, "--name"), (options.localOnly != nil, "--local-only"),
        ], command: command)
    }

    /// The first of the given flags fails `akit <command>`.
    static func refuse(_ given: [(set: Bool, flag: String)], command: String) throws {
        if let flag = given.first(where: \.set)?.flag { throw Failure(message: "\(flag) doesn't go with akit \(command).") }
    }

    /// `akit sessions import`: one importer at a time; a second one exits quietly.
    private static func sessions(_ args: inout Arguments, options: Options, env: HarnessEnvironment, projectsRoot: URL,
                                 out: (String) -> Void) async throws -> Int32 {
        let quiet = args.flag("--quiet")
        let subcommand = args.positional()
        try args.finish()
        guard subcommand == "import" else { throw Failure(message: "Use: akit sessions import [--json] [--quiet]") }
        let paths = InsightsPaths(env: env)
        guard let lock = try ImportLock.acquire(paths.lock) else {
            if !quiet { out("Import already running.") }
            return 0
        }
        defer { withExtendedLifetime(lock) {} }
        let report = try await SessionImporter.importAndBind(env: env, projectsRoot: projectsRoot,
                                                             database: try IndexSchema.open(paths.database))
        // Signals and the code checks of active modes follow every import, still under the lock.
        let upkeep = await AnalysisUpkeep.afterImport(env: env)
        if options.json {
            out(encode(report))
        } else if !quiet {
            out(importText(report))
            if let upkeep { out(upkeep) }
        }
        return 0
    }

    static func importText(_ report: ImportReport) -> String {
        var lines: [String] = []
        if report.sources == 0 {
            lines.append("Nothing new in the session logs (\(report.ms) ms).")
        } else {
            let bytes = ByteCountFormatter.string(fromByteCount: Int64(report.newBytes), countStyle: .file)
            lines.append("Read \(count(report.sources, "file")) (\(bytes)) in \(report.ms) ms. Added \(count(report.sessions, "session")), "
                         + "\(count(report.requests, "request")), \(count(report.toolCalls, "tool call")), \(count(report.skillCalls, "skill call")).")
        }
        if report.spoolLines > 0 { lines.append("Read \(count(report.spoolLines, "spool line")) (session starts, applies, marks, ratings).") }
        if report.pending > 0 { lines.append("\(count(report.pending, "file")) left for the next run.") }
        if report.bindings > 0 { lines.append("Bound \(count(report.bindings, "session")) to projects (new or changed).") }
        if report.bindingsPending > 0 { lines.append("\(count(report.bindingsPending, "session")) left to bind in the next run.") }
        lines += report.skipped.map { "Skipped \($0.path): \($0.reason)" }
        return lines.joined(separator: "\n")
    }

    /// `akit stats`: owners, ≈ context space and calls of every listed skill.
    /// `akit stats --debug`: what the index recorded per session, to check the parsers.
    /// `akit stats bindings`: how sessions are bound to projects.
    private static func stats(_ args: inout Arguments, options: Options, env: HarnessEnvironment, cwd: URL, projectsRoot: URL,
                              projectRoots: [URL], hostName: String, hardwareHash: () -> String?, runner: CommandRunner?, out: (String) -> Void,
                              err: (String) -> Void) async throws -> Int32 {
        // Value flags before the subcommand word, so a value (`--project bindings`) is never taken for it.
        let session = args.value("--session")
        let bindingList = args.value("--bindings")
        let projectArgument = args.value("--project")
        let daysText = args.value("--days")
        let toText = args.value("--to")
        let topText = args.value("--top")
        let debug = args.flag("--debug")
        let all = args.flag("--all")
        let details = args.flag("--details")
        let unused = args.flag("--unused")
        let atText = args.value("--at")
        let subcommand = args.positional()
        let note = subcommand == "mark" || subcommand == "skill" ? args.positional() : nil
        try args.finish()
        if let subcommand, !["bindings", "changes", "listing", "loops", "mark", "skill", "tools"].contains(subcommand) {
            throw Failure(message: "Unknown “akit stats \(subcommand)”. Use: akit stats [--project X|--all], akit stats tools, akit stats listing, "
                          + "akit stats loops, "
                          + "akit stats skill NAME, akit stats bindings, akit stats changes, akit stats mark \"<note>\" [--at DATE], "
                          + "or akit stats --debug.")
        }
        let days = try positiveNumber(daysText, "--days"), top = try positiveNumber(topText, "--top")
        if projectArgument != nil, all { throw Failure(message: "--project and --all don't go together.") }
        // A date range (`--from DAY [--to DAY]`) only for the skill and tool tables and the listing; `--from` is read with
        // the global options.
        let ranged = options.from != nil || toText != nil
        if ranged, debug || (subcommand != nil && !["tools", "listing", "loops"].contains(subcommand)) {
            throw Failure(message: "--from and --to go with akit stats, akit stats tools, akit stats listing and akit stats loops.")
        }
        if ranged, days != nil { throw Failure(message: "--days and --from/--to don't go together.") }
        guard !ranged || options.from != nil else { throw Failure(message: "--to needs --from: akit stats --from YYYY-MM-DD [--to YYYY-MM-DD].") }
        let range: DayRange?
        do {
            range = try options.from.map { try DayRange.parse(from: $0, to: toText) }
        } catch let error as DayRange.ParseError {
            throw Failure(message: error.message)
        }
        if atText != nil, subcommand != "mark" { throw Failure(message: "--at goes with akit stats mark.") }
        if subcommand == "mark" {
            try refuse([(debug, "--debug"), (session != nil, "--session"), (bindingList != nil, "--bindings"),
                        (projectArgument != nil, "--project"), (all, "--all"), (days != nil, "--days"), (top != nil, "--top"),
                        (details, "--details"), (unused, "--unused"), (options.json, "--json")], command: "stats mark")
            return try mark(note, at: atText, env: env, out: out)
        }
        if subcommand == "skill" {
            try refuse([(debug, "--debug"), (session != nil, "--session"), (projectArgument != nil, "--project"), (all, "--all"),
                        (top != nil, "--top"), (details, "--details"), (unused, "--unused")], command: "stats skill")
            guard let note, !note.isEmpty else { throw Failure(message: "Use: akit stats skill NAME [--days N] [--bindings LIST] [--json].") }
        } else if subcommand == "loops" {
            try refuse([(debug, "--debug"), (session != nil, "--session"), (top != nil, "--top"), (details, "--details"),
                        (unused, "--unused")], command: "stats loops")
        } else if subcommand == "listing" {
            try refuse([(debug, "--debug"), (session != nil, "--session"), (top != nil, "--top"), (details, "--details"),
                        (unused, "--unused")], command: "stats listing")
        } else if subcommand == "changes" {
            try refuse([(debug, "--debug"), (session != nil, "--session"), (bindingList != nil, "--bindings"), (days != nil, "--days"),
                        (top != nil, "--top"), (details, "--details"), (unused, "--unused")], command: "stats changes")
        } else if subcommand == "bindings" {
            try refuse([(debug, "--debug"), (session != nil, "--session"), (projectArgument != nil, "--project"), (all, "--all"),
                        (top != nil, "--top"), (details, "--details"), (unused, "--unused")], command: "stats bindings")
        } else if debug {
            try refuse([(bindingList != nil, "--bindings"), (projectArgument != nil, "--project"), (all, "--all"),
                        (days != nil, "--days"), (top != nil, "--top"), (details, "--details"), (unused, "--unused")],
                       command: "stats --debug")
        } else if session != nil {
            throw Failure(message: "--session goes with akit stats --debug.")
        }
        if subcommand == "tools", debug { throw Failure(message: "--debug doesn't go with akit stats tools.") }
        let bindingSet = try BindingSet.parse(bindingList)
        if let problem = MachineProfile.load(home: env.homeDirectory).problem { err("akit: \(problem)") }
        let database = try IndexSchema.open(InsightsPaths(env: env).database)
        let imported = try await QuickImport.run(env: env, projectsRoot: projectsRoot, database: database)
        if subcommand == "bindings" {
            let report = try IndexQueries.bindingStats(database, set: bindingSet, notes: imported.notes, days: days ?? InsightsStats.defaultDays,
                                                     home: env.homeDirectory.path, templates: ProjectBinder.pathTemplates(env: env))
            out(options.json ? encode(report) : bindingStatsText(report))
            return 0
        }
        if debug {
            let sessions = try IndexQueries.debugStats(database, session: session)
            if let session, sessions.isEmpty { throw Failure(message: "No session “\(session)” in the index.") }
            let report = DebugStats(sessions: sessions, notes: imported.notes + (try IndexQueries.debugNotes(database, sessions: sessions)))
            out(options.json ? encode(report) : debugStatsText(report))
            return 0
        }
        if subcommand == "skill", let name = note {
            let report = try SkillCalls.report(database, skill: name, days: days ?? InsightsStats.defaultDays, bindings: bindingSet,
                                               brain: Brain.load(from: try brainRoot(options, cwd: cwd, env: env)), env: env,
                                               hardware: hardwareHash(), notes: imported.notes)
            out(options.json ? encode(report) : skillCallsText(report))
            return 0
        }
        var project: String?
        if let projectArgument { project = await projectID(argument: projectArgument, cwd: cwd, projectsRoot: projectsRoot, env: env) }
        if subcommand == "listing" {
            let brain = Brain.load(from: try brainRoot(options, cwd: cwd, env: env))
            let inputs = try await Recommender.inputs(env: env, database: database, brain: brain, project: project, projectsRoot: projectsRoot,
                                                      projectRoots: projectRoots, hostName: hostName, hardware: hardwareHash(), run: runner)
            let recommendations = try Recommender.recommend(database, options: .init(project: project, bindings: bindingSet, top: nil), inputs: inputs)
            let folder = projectArgument.map { resolve($0, cwd: cwd, env: env) }.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil }
            let report = try SkillListing.report(database, days: days ?? InsightsStats.defaultDays, range: range, project: project,
                                                 bindings: bindingSet,
                                                 settings: SkillListing.settings(env: env, project: folder, environment: env.variables),
                                                 dropping: SkillListing.fixSkills(recommendations))
            out(options.json ? encode(report) : listingText(report))
            for note in imported.notes where options.json { err("note: \(note)") }
            return 0
        }
        if subcommand == "loops" {
            let report = try LoopsLoad.report(env: env, days: days ?? InsightsStats.defaultDays, range: range, project: project,
                                              bindings: bindingSet)
            out(options.json ? encode(report) : report.text)
            for note in imported.notes where options.json { err("note: \(note)") }
            return 0
        }
        if subcommand == "tools" {
            let full = try ToolStats.report(database, days: days ?? InsightsStats.defaultDays, range: range, project: project, bindings: bindingSet,
                                            importNotes: imported.notes)
            let report = unused ? full.unusedOnly() : full
            out(options.json ? encode(report) : toolsText(report, top: top ?? (details ? nil : InsightsStats.defaultTop),
                                                          details: details, unusedOnly: unused))
            return 0
        }
        let brainRoot = try brainRoot(options, cwd: cwd, env: env)
        var inputs = try await InsightsStats.inputs(env: env, database: database, brain: Brain.load(from: brainRoot),
                                                    projectsRoot: projectsRoot, projectRoots: projectRoots, hostName: hostName, hardware: hardwareHash(),
                                                    run: runner)
        if subcommand == "changes" {
            let report = try BeforeAfter.report(database, env: env, descriptions: inputs.descriptions, project: project,
                                                notes: imported.notes)
            if options.json {
                out(encode(report))
                for note in report.notes { err("note: \(note)") }
            } else {
                out(changesText(report, project: project))
            }
            return 0
        }
        inputs.importNotes = imported.notes
        inputs.importRunning = imported.running
        let report = try InsightsStats.report(database, options: .init(days: days ?? InsightsStats.defaultDays, project: project,
                                                                       bindings: bindingSet,
                                                                       top: top ?? (details ? nil : InsightsStats.defaultTop),
                                                                       unusedOnly: unused, range: range),
                                              inputs: inputs)
        out(options.json ? encode(report) : statsText(report, details: details, unusedOnly: unused))
        return 0
    }

    /// `akit stats mark "<note>" [--at DATE]`: a spool line the next import turns into a before/after anchor.
    private static func mark(_ note: String?, at atText: String?, env: HarnessEnvironment, now: Date = Date(),
                             out: (String) -> Void) throws -> Int32 {
        let text = note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !text.isEmpty else { throw Failure(message: "Use: akit stats mark \"<note>\" [--at DATE], e.g. akit stats mark \"Disabled the marketing plugin\".") }
        guard text.count <= Spool.maxNoteLength else { throw Failure(message: "The note is longer than \(Spool.maxNoteLength) characters.") }
        var date = now
        if let atText {
            guard let parsed = BeforeAfter.date(from: atText) else {
                throw Failure(message: "--at needs a date like 2026-09-26 or 2026-09-26T14:30 (local time).")
            }
            guard parsed <= now else { throw Failure(message: "--at is in the future.") }
            date = parsed
        }
        do {
            try Spool.mark(text, at: date, home: env.homeDirectory, now: now)
        } catch {
            throw Failure(message: error.message)
        }
        out("Marked \(localMinute(date)): \(text). akit stats changes compares first-request context "
            + "before and after it.")
        return 0
    }

    /// `akit stats skill NAME`: the skill's calls per project, on this Mac and on the others.
    static func skillCallsText(_ report: SkillCallsReport) -> String {
        func calls(_ model: Int, _ user: Int, pi: Int = 0) -> String {
            var parts: [String] = []
            if model > 0 { parts.append("\(model) by the model" + (pi > 0 ? " (\(pi) in Pi)" : "")) }
            if user > 0 { parts.append("\(user) by the user") }
            return "\(count(model + user, "call"))" + (parts.isEmpty ? "" : " (\(parts.joined(separator: ", ")))")
        }
        var lines = ["\(report.skill): calls in the last \(report.window.days) days, by project (sessions bound at "
                     + "\(report.bindings.joined(separator: ", ")))."]
        lines.append("This Mac:")
        if report.projects.isEmpty { lines.append("  no calls") }
        for place in report.projects {
            lines.append("  \(place.project ?? "not bound to a project"): \(calls(place.modelCalls, place.userCalls, pi: place.piModelCalls)) "
                         + "in \(count(place.sessions, "session")); last call \(place.lastCall.map(localDay) ?? "none")")
        }
        let others = report.otherMacs
        if others.macs > 0 || !others.projects.isEmpty {
            lines.append("Other Macs (their usage summaries in the brain):")
            for project in others.projects {
                lines.append("  \(project.project): \(calls(project.modelCalls, project.userCalls)) on \(count(project.macs, "Mac"))")
            }
            if others.outsideProjects > 0 { lines.append("  outside their project summaries: \(count(others.outsideProjects, "call"))") }
        }
        let projects = Set(report.projects.compactMap(\.project) + others.projects.map(\.project))
        if (1...2).contains(projects.count), (report.unbound?.calls ?? 0) == 0, others.outsideProjects == 0 {
            lines.append("Only \(projects.sorted().joined(separator: " and ")) call\(projects.count == 1 ? "s" : "") it: "
                         + "akit move skill \(report.skill) --to \(projects.sorted().joined(separator: ",")) moves it there.")
        }
        lines += report.notes.map { "note: \($0)" }
        return lines.joined(separator: "\n")
    }

    /// `akit stats tools`: MCP servers, then tools, unused ones first.
    /// `akit stats listing`: the settings, the measured listing against its budget, and the fix order.
    static func listingText(_ report: ListingReport) -> String {
        let settings = report.settings, sessions = report.sessions
        func percent(_ value: Double) -> String { String(format: "%g%%", (value * 1000).rounded() / 10) }
        let period = report.range.map { "\($0.first) – \($0.last)" } ?? "last \(report.days) days"
        var lines = ["Claude Code's skill listing, \(period) (\(report.project.map { "sessions of \($0)" } ?? "all sessions on this Mac")):"]
        lines.append("Budget: \(percent(settings.fraction)) of the context window (skillListingBudgetFraction \(settings.fraction), \(settings.fractionFrom))"
                     + "; descriptions cut at \(settings.maxDescChars) characters (skillListingMaxDescChars, \(settings.maxDescCharsFrom)).")
        if let budget = settings.envBudget {
            lines.append("SLASH_COMMAND_TOOL_CHAR_BUDGET=\(budget) in this shell: Claude Code started from it uses \(budget) characters instead.")
        }
        lines += settings.problems.map { "problem: \($0)" }
        guard sessions.count > 0 else {
            lines.append("No Claude Code session with a skill listing in this window.")
            return (lines + report.notes.map { "note: \($0)" }).joined(separator: "\n")
        }
        lines.append("\(count(sessions.count, "session")): listing median \(sessions.medianChars) characters (p90 \(sessions.p90Chars)), "
                     + "\(sessions.medianFullChars) with every description, against a budget of \(sessions.medianBudget) (median session); "
                     + "\(sessions.overBudget) over budget (\(percent(sessions.share))).")
        if let needed = report.now.neededFraction {
            lines.append(needed > 1 ? "Even the whole context window (fraction 1) can't hold every description."
                         : "Every description would have fit at skillListingBudgetFraction \(needed) (≈ \(ContextSize.short(report.now.extraTokensPerRequest)) tokens more per request).")
            lines.append("Fix order:")
            if let after = report.afterFixes {
                lines.append("  1. The recommendations (akit recommend): \(count(report.fixSkills.count, "skill")) out of the listing (manual, moved, a plugin off) "
                             + (after.overBudget == 0 ? "fits every session." : "leaves \(count(after.overBudget, "session")) over budget."))
            } else {
                lines.append("  1. No recommendation takes a skill out of the listing now; make unused skills manual or move them (akit stats --unused, akit move skill).")
            }
            if let budget = settings.envBudget, (report.afterFixes ?? report.now).overBudget > 0 {
                lines.append("  2. SLASH_COMMAND_TOOL_CHAR_BUDGET=\(budget) wins over skillListingBudgetFraction: raise or unset it in the shell instead.")
            } else if let raise = report.raiseTo {
                let extra = (report.afterFixes ?? report.now).extraTokensPerRequest
                lines.append("  2. Then raise skillListingBudgetFraction to \(raise) in \(settings.file) (≈ \(ContextSize.short(extra)) tokens more per request; the app's Raise Budget… writes it).")
            }
        } else {
            lines.append("Every description fit its budget.")
        }
        lines += report.notes.map { "note: \($0)" }
        return lines.joined(separator: "\n")
    }

    static func toolsText(_ report: ToolsReport, top: Int?, details: Bool, unusedOnly: Bool) -> String {
        let summary = report.summary
        let scope = report.scope.project.map { "project \($0) (sessions bound at \(report.scope.bindings.joined(separator: ", ")))" }
            ?? "all sessions on this Mac"
        func last(_ iso: String?) -> String { iso.map { "last call \(localDay($0))" } ?? "no call recorded" }
        var lines = ["\(report.window.title), \(scope): \(count(summary.sessions, "session")), "
                     + "\(summary.sessionsWithToolList) with a full tool list; \(count(summary.calls, "tool call"))."]
        lines.append("")
        if report.servers.isEmpty {
            lines.append(unusedOnly ? "No unused MCP servers in this window." : "No MCP server tools in this window.")
        } else {
            lines.append(unusedOnly ? "Unused MCP servers (no call in the window):" : "MCP servers, unused first:")
            for server in report.servers {
                let use = server.unused ? "unused" : "\(count(server.calls, "call"))"
                lines.append("  \(server.name): \(use); \(server.toolsCalled) of \(count(server.tools, "tool")) called; "
                             + "available in \(count(server.availableSessions, "session")); \(last(server.lastCall))")
                if details, !server.unused, !server.unusedTools.isEmpty {
                    lines.append("    unused tools: " + server.unusedTools.joined(separator: ", "))
                }
            }
        }
        lines.append("")
        let shown = top.map { Array(report.tools.prefix(max(0, $0))) } ?? report.tools
        if shown.isEmpty {
            lines.append(unusedOnly ? "No unused tools in this window." : "No tools in this window.")
        } else {
            let all = shown.count == report.tools.count
            lines.append(unusedOnly ? "\(all ? "Unused tools" : "Top \(shown.count) unused tools") (no call in the window), most available first:"
                         : "\(all ? "Tools" : "Top \(shown.count) tools"), unused first (most available first), then by calls:")
            for tool in shown {
                let use = tool.unused ? "unused" : "\(count(tool.calls, "call")) in \(count(tool.calledSessions, "session"))"
                lines.append("  \(tool.name): \(use); available in \(count(tool.availableSessions, "session")) on "
                             + "\(count(tool.availableDays, "day")); \(last(tool.lastCall))")
            }
            if shown.count < report.tools.count {
                lines.append("\(count(report.tools.count - shown.count, "more tool")): --top N, or --details for all.")
            }
        }
        lines += report.notes.map { "note: \($0)" }
        return lines.joined(separator: "\n")
    }

    /// The local day of an ISO 8601 time: `2026-09-26`.
    static func localDay(_ iso: String) -> String {
        guard let date = try? Date(iso, strategy: .iso8601) else { return iso }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    static func changesText(_ report: ChangesReport, project: String?) -> String {
        let short = ContextSize.short
        func signed(_ n: Int) -> String { n > 0 ? "+" + short(n) : short(n) }
        var lines = ["First-request context (recorded tokens) of sessions within \(Int(BeforeAfter.window / 86_400)) days before and "
                     + "after each change, with the same harness version and model"
                     + (project.map { ", applies of \($0) and marks" } ?? "") + ":"]
        if report.changes.isEmpty {
            lines.append("No changes yet: akit apply records one, akit stats mark \"<note>\" [--at DATE] one made by hand.")
        }
        for change in report.changes {
            let what = change.anchor == "mark" ? "mark “\(change.note ?? "")”" : "apply \(change.project ?? "")"
            let scope = change.scope.project.map { "sessions of \($0)" } ?? "all sessions on this Mac"
            lines.append("\(localMinute(change.date))  \(what) (\(scope))")
            guard change.isMeasured, let group = change.group, let before = change.before, let after = change.after else {
                lines.append("  not enough data: \(change.reason ?? "")")
                continue
            }
            lines.append("  \(group.harness) \(group.harnessVersion ?? "?"), \(group.model ?? "unknown model"): before "
                         + "\(count(before.sessions, "session")), median \(short(before.median)); after \(count(after.sessions, "session")), "
                         + "median \(short(after.median)); change \(signed(change.deltaTokens ?? 0)) tokens")
            let left = change.left ?? [], joined = change.joined ?? []
            if left.isEmpty, joined.isEmpty {
                lines.append("  skill listing unchanged")
            } else {
                var parts: [String] = []
                if !left.isEmpty { parts.append("\(count(left.count, "skill")) left") }
                if !joined.isEmpty { parts.append("\(count(joined.count, "skill")) joined") }
                lines.append("  skill listing: \(parts.joined(separator: ", ")), \(signed(change.deltaChars ?? 0)) description characters"
                             + (change.k.map { "; k ≈ \(String(format: "%.1f", $0)) characters per token (\(change.script ?? "latin"))" } ?? ""))
            }
        }
        let calibration = report.calibration
        lines.append("")
        func k(_ value: Double, _ script: String, _ pairs: Int) -> String {
            let source = pairs >= ContextSize.minimumPairs ? "calibrated from \(count(pairs, "pair"))"
                : "default; \(count(pairs, "accepted pair")), \(ContextSize.minimumPairs) needed"
            return "\(String(format: "%.1f", value)) \(script) (\(source))"
        }
        lines.append("≈ sizes use k " + k(calibration.latin, "Latin", calibration.latinPairs) + ", "
                     + k(calibration.cyrillic, "Cyrillic", calibration.cyrillicPairs) + ".")
        lines += report.notes.map { "note: \($0)" }
        return lines.joined(separator: "\n")
    }

    static func statsText(_ report: StatsReport, details: Bool, unusedOnly: Bool = false) -> String {
        let short = ContextSize.short
        let summary = report.summary
        let scope = report.scope.project.map { "project \($0) (sessions bound at \(report.scope.bindings.joined(separator: ", ")))" }
            ?? "all sessions on this Mac"
        var lines = ["\(report.window.title), \(scope): \(count(summary.sessions, "session")), \(count(summary.requests, "request"))."]
        if summary.sessions > 0 {
            lines.append("First-request context (recorded): median \(short(summary.firstRequestContext.median)) tokens, "
                         + "p90 \(short(summary.firstRequestContext.p90)).")
            lines.append("Skill listing: ≈ \(short(summary.approxListingTokensPerRequest)) tokens per request.")
        }
        let owners = summary.byOwner.filter { $0.skills > 0 }
        if !owners.isEmpty {
            lines.append("")
            lines.append("By owner (skills, ≈ tokens per request when listed):")
            lines += owners.map { "  \(ownerLabel($0.owner)): \(count($0.skills, "skill")), ≈ \(short($0.approxTokens))" }
        }
        lines.append("")
        if report.skills.isEmpty {
            lines.append(unusedOnly ? "No unused skills in this window." : "No skill listings in this window.")
        } else {
            let all = details && report.omitted.skills == 0
            lines.append(unusedOnly
                ? "\(all ? "Unused skills" : "Top \(report.skills.count) unused skills") (no call in the window) by ≈ context space:"
                : "\(all ? "Skills" : "Top \(report.skills.count)") by ≈ context space (tokens × requests):")
            for skill in report.skills {
                let owner = [ownerLabel(skill.owner.kind), skill.owner.name].compactMap { $0 }.joined(separator: " ")
                var line = "  \(skill.name) (\(owner)): ≈ \(short(skill.approxContextSpace)) context space, "
                    + "≈ \(short(skill.approxTokens)) tokens per request; "
                    + "listed with its description in \(count(skill.listedSessions, "session")) on \(count(skill.listedDays, "day")); "
                    + "model calls \(skill.modelCalls) (\(Int((skill.callRate * 100).rounded()))% of those sessions), user calls \(skill.userCalls)"
                if skill.piModelCalls > 0 { line += ", in Pi \(skill.piModelCalls)" }
                line += skill.lastCall.map { "; last call \(localDay($0))" } ?? "; no call recorded"
                lines.append(line)
                if details {
                    let versions = skill.descriptionVersions > 1 ? ", \(skill.descriptionVersions) description texts seen" : ""
                    lines.append("    counted since its description window start \(skill.windowStart)\(versions)")
                }
            }
            if report.omitted.skills > 0 { lines.append("\(count(report.omitted.skills, "more skill")): --top N, or --details for all.") }
            lines.append("Model calls count in every session that listed the skill, by name only too (they protect it); "
                         + "the % counts only the sessions with its description.")
        }
        if let dropped = report.droppedDescriptions.text {
            lines.append("")
            lines.append(dropped)
        }
        lines += report.notes.map { "note: \($0)" }
        return lines.joined(separator: "\n")
    }

    struct DebugStats: Encodable {
        let sessions: [IndexQueries.SessionDebug]
        let notes: [String]
    }

    static func debugStatsText(_ report: DebugStats) -> String {
        func size(_ bytes: Int) -> String { ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file) }
        var lines: [String] = []
        if report.sessions.isEmpty { lines.append("No sessions in the index yet.") }
        for session in report.sessions {
            let version = session.harnessVersion.map { " (\(session.harness) \($0))" } ?? ""
            lines.append("\(session.key)  \(session.started ?? "no date")\(version)")
            lines.append("  \(session.requests) requests; first request context: \(session.firstRequestContext.map { "\($0) tokens" } ?? "none")")
            lines.append("  listed: \(session.listings) skills, ≈ \(session.listedChars) description chars")
            lines.append("  skill calls: \(session.modelCalls) by the model, \(session.userCalls) by the user, "
                         + "\(session.subagentCalls) in \(session.subagentRuns) subagent runs; "
                         + "\(session.userCommands) built-in commands (/model, /clear …)")
            if !session.largestToolOutputs.isEmpty {
                lines.append("  largest tool outputs: " + session.largestToolOutputs.map { "\($0.name) \(size($0.bytes))" }.joined(separator: ", "))
            }
        }
        lines += report.notes.map { "note: \($0)" }
        return lines.joined(separator: "\n")
    }

    static func bindingStatsText(_ report: IndexQueries.BindingStats) -> String {
        func counts(_ names: [String], _ values: [String: Int]) -> String {
            names.map { "\($0) \(values[$0] ?? 0)" }.joined(separator: ", ")
        }
        let total = report.byMethod.values.reduce(report.undecided, +)
        var lines = ["Project bindings of \(total) sessions\(report.undecided > 0 ? " (\(report.undecided) not decided yet)" : ""):",
                     "  by method: " + counts(BindingMethod.allCases.map(\.rawValue), report.byMethod),
                     "  by confidence: " + counts(Confidence.allCases.map(\.rawValue) + ["none"], report.byConfidence)]
        let recent = report.recent
        let share = recent.share.map { " (\(Int(($0 * 100).rounded()))%)" } ?? ""
        lines.append("Last \(recent.days) days: \(recent.bound) of \(recent.sessions) main sessions bound at "
                     + report.bindingSet.joined(separator: ", ") + share + ".")
        if !report.unboundFolders.isEmpty {
            lines.append("Unbound folders (latest first):")
            lines += report.unboundFolders.map { "  \($0)" }
        }
        if !report.suggestedTemplates.isEmpty {
            lines.append("Path templates that would bind more sessions (add to \"pathTemplates\" in ~/.akit/insights.json):")
            lines += report.suggestedTemplates.map { "  \($0.template)  \($0.sessions) sessions (\($0.repositories.joined(separator: ", ")))" }
        }
        lines += report.notes.map { "note: \($0)" }
        return lines.joined(separator: "\n")
    }

    /// `akit insights install|status|uninstall|publish`. Without a brain only the Pi and launchd parts and status work.
    private static func insights(_ args: inout Arguments, options: Options, env: HarnessEnvironment, cwd: URL, projectsRoot: URL,
                                 hostName: String, hardwareHash: () -> String?, out: (String) -> Void, err: (String) -> Void,
                                 trash: (URL) throws -> URL?, runner: CommandRunner?) async throws -> Int32 {
        let onlyName = args.value("--only")
        let dryRun = args.flag("--dry-run")
        let subcommand = args.positional()
        try args.finish()
        let usage = "Use: akit insights install [--only claude|pi|launchd] [--dry-run] [--yes] | status [--json] | uninstall [--yes] | publish [--dry-run]"
        var only: CaptureInstaller.Part?
        if let onlyName {
            guard let part = CaptureInstaller.Part(rawValue: onlyName), subcommand == "install" else { throw Failure(message: usage) }
            only = part
        }
        if dryRun, subcommand == "status" { throw Failure(message: usage) }
        let brainRoot = try brainRoot(options, cwd: cwd, env: env)
        let brain = Brain.load(from: brainRoot)
        if subcommand == "publish" {
            guard let brain else { throw Failure(message: "No brain repo at \(brainRoot.path); usage summaries are published there.") }
            if let problem = MachineProfile.load(home: env.homeDirectory).problem { err("akit: \(problem)") }
            let database = try IndexSchema.open(InsightsPaths(env: env).database)
            let imported = try await QuickImport.run(env: env, projectsRoot: projectsRoot, database: database)
            let outcome = try await SummaryPublisher.publish(env: env, brain: brain, database: database, hostName: hostName,
                                                             hardware: hardwareHash(), dryRun: dryRun)
            out(([publishText(outcome)] + imported.notes.map { "note: \($0)" }).joined(separator: "\n"))
            return 0
        }
        let installer = CaptureInstaller(env: env, brainRoot: brain?.root, run: runner)
        let plan: CaptureInstaller.Plan
        switch subcommand {
        case "status":
            let status = await installer.status()
            out(options.json ? encode(status) : insightsStatusText(status))
            return 0
        case "install":
            if brain == nil, only == nil || only == .claude {
                throw Failure(message: "No brain repo at \(brainRoot.path); the Claude plugin lives there. Use --only pi|launchd, or create a brain first (akit init).")
            }
            plan = await installer.installPlan(only: only)
        case "uninstall":
            plan = await installer.uninstallPlan()
        default:
            throw Failure(message: usage)
        }
        out(plan.text)
        if subcommand != "status", options.yes, !dryRun {
            // Installing by hand undoes a no given in akit setup, for what it installs;
            // uninstalling is a no, so the next akit setup doesn't put capture back.
            do {
                if subcommand == "install" {
                    try installer.saveInstalled(only.map { [$0] } ?? CaptureInstaller.Part.allCases)
                } else {
                    try installer.save(.init(declined: true))
                }
            } catch {
                err("akit: couldn't update \(InsightsPaths(env: env).settings.path): \(error.localizedDescription)")
            }
        }
        let refused: Int32 = plan.refused.isEmpty ? 0 : 1
        guard !plan.isEmpty else { return refused }
        guard options.yes, !dryRun else {
            out("Run again with --yes to do it.")
            return refused
        }
        let failures = try await installer.execute(plan, trash: trash)
        out((failures.isEmpty ? ["Done."] : failures).joined(separator: "\n"))
        return failures.isEmpty ? refused : 1
    }

    /// `akit recommend`, `akit recommend apply ID`, `akit recommend dismiss ID`.
    private static func recommend(_ args: inout Arguments, options: Options, env: HarnessEnvironment, cwd: URL, projectsRoot: URL,
                                  projectRoots: [URL], hostName: String, hardwareHash: () -> String?, runner: CommandRunner?, out: (String) -> Void,
                                  err: (String) -> Void) async throws -> Int32 {
        // Value flags before the subcommand word, so a value (`--project apply`) is never taken for it.
        let bindingList = args.value("--bindings")
        let projectArgument = args.value("--project")
        let minSessionsText = args.value("--min-sessions")
        let minDaysText = args.value("--min-days")
        let all = args.flag("--all")
        let details = args.flag("--details")
        let subcommand = args.positional()
        let id = subcommand == "apply" || subcommand == "dismiss" ? args.positional() : nil
        try args.finish()
        let usage = "Use: akit recommend [--project X|--all] [--details] [--json] [--min-sessions N] [--min-days D] [--bindings LIST], "
            + "akit recommend apply ID [--yes], or akit recommend dismiss ID [--yes]"
        if let subcommand, (subcommand != "apply" && subcommand != "dismiss") || id == nil { throw Failure(message: usage) }
        if projectArgument != nil, all { throw Failure(message: "--project and --all don't go together.") }
        if subcommand == nil, options.yes { throw Failure(message: "--yes goes with akit recommend apply or dismiss.") }
        if subcommand != nil, options.json || details { throw Failure(message: "\(options.json ? "--json" : "--details") doesn't go with akit recommend \(subcommand ?? "").") }
        var recommendOptions = Recommender.Options(bindings: try BindingSet.parse(bindingList),
                                                   top: details || subcommand != nil ? nil : Recommender.defaultTop)
        if let minSessions = try positiveNumber(minSessionsText, "--min-sessions") { recommendOptions.minSessions = minSessions }
        if let minDays = try positiveNumber(minDaysText, "--min-days") { recommendOptions.minDays = minDays }
        let machine = MachineProfile.load(home: env.homeDirectory)
        if let problem = machine.problem { err("akit: \(problem)") }
        if let projectArgument {
            recommendOptions.project = await projectID(argument: projectArgument, cwd: cwd, projectsRoot: projectsRoot, env: env)
        }
        let brainRoot = try brainRoot(options, cwd: cwd, env: env)
        let brain = Brain.load(from: brainRoot)
        let (database, inputs) = try await Recommender.prepare(env: env, brain: brain, project: recommendOptions.project,
                                                               projectsRoot: projectsRoot, projectRoots: projectRoots, hostName: hostName,
                                                               hardware: hardwareHash(), run: runner)
        guard let subcommand, let id else {
            let report = try Recommender.recommend(database, options: recommendOptions, inputs: inputs)
            if options.json {
                out(encode(report))
                for note in report.notes { err("note: \(note)") }
            } else {
                out(recommendText(report, details: details))
            }
            return 0
        }

        // The id names its scope: the one given, else the global one, then every project known here.
        var found = try Recommender.recommend(database, options: recommendOptions, inputs: inputs).recommendations.first { $0.id == id }
        if found == nil, projectArgument == nil {
            for project in try Recommender.knownProjects(database, brain: brain, home: env.homeDirectory, bindings: recommendOptions.bindings) {
                var scoped = recommendOptions
                scoped.project = project
                let projectInputs = try await Recommender.scoped(inputs, to: project, env: env, database: database, run: runner)
                found = try Recommender.recommend(database, options: scoped, inputs: projectInputs).recommendations.first { $0.id == id }
                if found != nil { break }
            }
        }
        guard let recommendation = found else {
            throw Failure(message: "No recommendation \(id) now. Run akit recommend to see the current ones (with the same --project, --min-sessions and --min-days).")
        }
        let confirm = "Run again with --yes to do it."
        if recommendation.stale {
            out("Other Macs' summaries are old (\(recommendation.staleMachines.joined(separator: ", "))): run akit sync first, they may have called \(recommendation.subject) since.")
        }
        if subcommand == "apply" {
            guard let patch = recommendation.patch, let layer = recommendation.action.layer, let brain else {
                throw Failure(message: "\(id) is advice, not a layer patch; nothing to apply. \(recommendation.action.text ?? "") "
                              + "To hide it: akit recommend dismiss \(id).")
            }
            out((["Set \(recommendation.skill) to manual in \(LayerPatch.path(layer: layer)):"]
                 + TextDiff.unified(TextDiff.lines(from: patch.before, to: patch.after))).joined(separator: "\n"))
            guard options.yes else { out(confirm); return 0 }
            try await LayerPatch.commit(skill: recommendation.skill, layer: layer, change: .manual, before: patch.before, after: patch.after,
                                        brain: brain.root, machine: machine, env: env)
            var lines = ["Committed “\(LayerPatch.Change.manual.message(skill: recommendation.skill, layer: layer))”."]
            let projects = Recommender.projectsUsing(layer, brain: brain, home: env.homeDirectory)
                .map { $0.hasPrefix("home/") ? "\($0) (akit apply --home)" : $0 }
            if !projects.isEmpty { lines.append("Run akit plan/apply in: \(projects.joined(separator: ", ")).") }
            if let note = recommendation.action.text { lines.append(note) }
            out(lines.joined(separator: "\n"))
            return 0
        }

        // Dismiss: a layer skill is pinned in its layer.yaml; advice is remembered with its evidence.
        if let patch = recommendation.patch, let layer = recommendation.action.layer, let brain {
            let after = try LayerPatch.edit(patch.before, skill: recommendation.skill, layer: layer, change: .keepAuto)
            out((["Keep \(recommendation.skill) auto in \(LayerPatch.path(layer: layer)):"]
                 + TextDiff.unified(TextDiff.lines(from: patch.before, to: after))).joined(separator: "\n"))
            guard options.yes else { out(confirm); return 0 }
            try await LayerPatch.commit(skill: recommendation.skill, layer: layer, change: .keepAuto, before: patch.before, after: after,
                                        brain: brain.root, machine: machine, env: env)
            out("Committed “\(LayerPatch.Change.keepAuto.message(skill: recommendation.skill, layer: layer))”.")
            return 0
        }
        let space = recommendation.evidence.approxContextSpace
        out("Dismiss \(id) (\(recommendation.subject)): hidden until its ≈ context space reaches ≈ \(Dismissals.showsAgainAt(space)) "
            + "(twice now's ≈ \(space)).")
        guard options.yes else { out(confirm); return 0 }
        let entry = Dismissals.Entry(id: id, at: Date().formatted(.iso8601), approxContextSpace: space)
        let url = try await Dismissals.dismiss(entry, project: recommendation.scope.project, brain: brain?.root, home: env.homeDirectory,
                                               machine: machine, env: env)
        out("Saved in \(url.path).")
        return 0
    }

    static func recommendText(_ report: RecommendReport, details: Bool) -> String {
        let short = ContextSize.short
        let rule = report.rule
        let scope = report.project.map { "project \($0), sessions bound at \(rule.bindings.joined(separator: ", "))" } ?? "all sessions"
        var lines = ["Auto skills the model never called: listed with their description in ≥ \(count(rule.minSessions, "session")) on ≥ \(count(rule.minDistinctDays, "day")), "
                     + "summed over this Mac and the other Macs' summaries (\(scope))."]
        if report.project == nil {
            lines.append("Global skills only one project called in the last \(Recommender.moveWindowDays) days, listed with their description in "
                         + "≥ \(count(rule.minSessions, "session")) outside it: move them there.")
        }
        let owners = report.summary.approxContextPerRequestByOwner.filter { $0.skills > 0 }
        if !owners.isEmpty {
            lines.append("≈ Context per request by owner: "
                         + owners.map { "\(ownerLabel($0.owner)) ≈ \(short($0.approxTokens)) (\(count($0.skills, "skill")))" }.joined(separator: ", ") + ".")
        }
        lines.append("≈ tokens = description characters / k (\(report.calibration.describe)).")
        lines.append("")
        if report.recommendations.isEmpty { lines.append("Nothing to recommend.") }
        for item in report.recommendations {
            let owner = [ownerLabel(item.owner.kind), item.owner.name].compactMap { $0 }.joined(separator: " ")
            let evidence = item.evidence
            let subject = item.skill == Recommender.wholePlugin ? owner : "\(item.skill) (\(owner))"
            lines.append("\(item.stale ? "[stale] " : "")\(item.id)  \(subject): \(item.type)")
            let period = evidence.from.map { from in " (\(from) … \(evidence.to ?? from))" } ?? ""
            let macs = evidence.machines.count > 1 ? " on \(evidence.machines.count) Macs" : ""
            let move = item.action.kind == RecommendReport.Action.moveToProject ? item.action.project : nil
            if let move {
                lines.append("  only used in \(move) (\(count(item.action.calls ?? 0, "call")) / \(Recommender.moveWindowDays) days); outside it listed "
                             + "with its description in \(count(evidence.sessions, "session")) on \(count(evidence.distinctDays, "day"))\(period)\(macs), "
                             + "never called there; ≈ \(short(evidence.approxContextSpace)) context space")
            } else {
                lines.append("  ≈ \(short(evidence.approxContextSpace)) context space; listed with its description in \(count(evidence.sessions, "session")) on "
                             + "\(count(evidence.distinctDays, "day"))\(period)\(macs); model calls 0 (rate < \(evidence.callRateBoundText) "
                             + "at 95%), user calls \(evidence.userCalls)")
            }
            if let skills = evidence.skills {
                let shown = details || skills.count <= 5 ? skills : Array(skills.prefix(5)) + ["… \(skills.count - 5) more"]
                lines.append("  skills: \(shown.joined(separator: ", "))")
            }
            if item.stale { lines.append("  other Macs' summaries are old (\(item.staleMachines.joined(separator: ", "))): run akit sync first") }
            if item.isPatch {
                lines.append("  patch: \(item.action.layer.map(LayerPatch.path) ?? "") mode auto → manual; akit recommend apply \(item.id) "
                             + "(or dismiss to keep it auto)")
                if details, let diff = item.action.diff { lines += diff.split(separator: "\n", omittingEmptySubsequences: false).map { "    \($0)" } }
            }
            if let text = item.action.text { lines.append("  \(item.isPatch ? "then" : "advice"): \(text)") }
            if let move { lines.append("  move: \(Recommender.moveCommand(skill: item.skill, project: move))") }
            if details {
                lines.append("  machines: " + evidence.machines.map { "\($0.name) (\($0.updated ?? "never")\($0.stale ? ", stale" : ""))" }
                    .joined(separator: ", "))
                if let binding = evidence.binding {
                    lines.append("  bound by \(binding.methods.joined(separator: ", ")) (lowest confidence \(binding.confidence ?? "none"))")
                }
            }
        }
        if report.omitted > 0 { lines.append("\(count(report.omitted, "more recommendation")): --details for all.") }
        if report.hiddenByDismissal > 0 { lines.append("Hidden by dismissal: \(report.hiddenByDismissal) (they return when their ≈ context space doubles).") }
        if !report.noData.isEmpty {
            lines.append("No data (Pi records no skill list): \(report.noData.map(\.skill).joined(separator: ", ")).")
        }
        lines += report.notes.map { "note: \($0)" }
        return lines.joined(separator: "\n")
    }

    static func publishText(_ outcome: SummaryPublisher.Outcome) -> String {
        let who = outcome.isWork ? "this work Mac's pseudonym \(outcome.key)" : "this Mac's id \(outcome.key)"
        var lines: [String] = []
        if outcome.dryRun {
            lines.append(outcome.changed.isEmpty ? "Usage summaries are up to date (\(who)); nothing to commit."
                         : "Would commit “\(outcome.message)”: \(outcome.changed.joined(separator: ", "))")
            if !outcome.local.isEmpty { lines.append("Would write on this Mac only: \(outcome.local.joined(separator: ", "))") }
            return lines.joined(separator: "\n")
        }
        lines.append(outcome.committed.isEmpty ? "Usage summaries are up to date (\(who)); nothing to commit."
                     : "Committed “\(outcome.message)”: \(outcome.committed.joined(separator: ", ")). akit sync pushes it.")
        if !outcome.local.isEmpty { lines.append("Project summaries kept on this Mac only: \(outcome.local.count) files.") }
        lines += outcome.notes.map { "note: \($0)" }
        return lines.joined(separator: "\n")
    }

    static func insightsStatusText(_ status: CaptureInstaller.Status) -> String {
        let claude = status.claude
        var lines = [
            "Claude plugin: brain \(claude.brainVersion ?? "none"), installed \(claude.installedVersion ?? (claude.claudeFound ? "no" : "no (Claude Code not found)")), this akit \(claude.akitVersion)"
                + (claude.enabled == false ? " (disabled)" : ""),
            "Pi extension: \(status.pi.state) (\(status.pi.path))",
            "Hourly import: " + (status.launchd.present ? "\(status.launchd.loaded ? "loaded" : "not loaded"), runs \(status.launchd.program ?? "?")"
                                 : "not installed"),
            "Last spool line: \(status.lastSpoolLine ?? "none")",
            "Last import: \(status.lastImport ?? "none")",
        ]
        if claude.versionMismatch { lines.append("Versions differ: run akit insights install --yes (and akit sync on the other Macs).") }
        return lines.joined(separator: "\n")
    }

    // MARK: - Remove

    private static func remove(kind: String?, name: String?, options: Options, env: HarnessEnvironment, cwd: URL,
                               projectsRoot: URL, hostName: String, installedTargets: [String],
                               out: (String) -> Void, trash: (URL) throws -> URL?) async throws -> Int32 {
        let brainRoot = try brainRoot(options, cwd: cwd, env: env)
        guard let brain = Brain.load(from: brainRoot) else { throw Failure(message: "No brain repo at \(brainRoot.path).") }
        let confirm = "Run again with --yes to do it."
        do {
            switch (kind, name) {
            case ("layer", let name?):
                let impact = BrainRemove.layerImpact(name, in: brain, home: env.homeDirectory)
                if !impact.requiredBy.isEmpty {
                    out("Can't remove \(name): required by \(impact.requiredBy.joined(separator: ", ")).")
                    return 1
                }
                var lines = ["Remove layer \(name): layers/\(name) goes to the Trash."]
                if !impact.projects.isEmpty {
                    lines.append("It is dropped from the answers of: \(impact.projects.joined(separator: ", ")). Re-apply those to take its files out.")
                }
                guard options.yes else { out((lines + [confirm]).joined(separator: "\n")); return 0 }
                try await BrainRemove.removeLayer(name, in: brain, env: env, trash: trash)
                out((lines + ["Done."]).joined(separator: "\n"))
            case ("skill", let name?):
                if let layer = options.from {
                    guard let found = brain.layers.first(where: { $0.name == layer }) else { throw Failure(message: "No layer named \(layer).") }
                    let edit = try BrainRemove.layerWithoutSkill(name, in: found)
                    out((["Remove \(name) from layers/\(layer)/layer.yaml:"] + TextDiff.unified(TextDiff.lines(from: edit.before, to: edit.after))).joined(separator: "\n"))
                    guard options.yes else { out(confirm); return 0 }
                    try await BrainRemove.removeSkill(name, fromLayer: layer, in: brain, env: env)
                    out("Done. Projects using \(layer) lose it on their next apply\(layer == "core" ? "; the home folder on akit apply --home" : "").")
                } else {
                    let users = BrainRemove.skillUsers(name, in: brain)
                    if !users.isEmpty {
                        out("Can't remove \(name): listed in \(users.joined(separator: ", ")). First: \(users.map { "akit remove skill \(name) --from \($0)" }.joined(separator: "; ")).")
                        return 1
                    }
                    guard options.yes else { out("Remove skill \(name): skills/\(name) goes to the Trash. \(confirm)"); return 0 }
                    try await BrainRemove.removeSkill(name, in: brain, env: env, trash: trash)
                    out("Done.")
                }
            case ("project", _):
                if options.home, name != nil { throw Failure(message: "--home and a project folder don't go together.") }
                let project = options.home ? env.homeDirectory : resolve(name ?? ".", cwd: cwd, env: env)
                let id = options.home ? homeID(hostName: hostName, env: env)
                    : await ProjectRecords.projectID(for: project, projectsRoot: projectsRoot, env: env)
                let store = ProjectStore.current(brain: brain.root, home: env.homeDirectory)
                guard let preview = ProjectForget.preview(id: id, folder: project, forHome: options.home, brain: brain, store: store,
                                                          piAgentDirSetting: env.variables["PI_CODING_AGENT_DIR"], env: env) else {
                    out("Nothing is saved for \(id).")
                    return 1
                }
                var lines = [preview.ownRecord ? "Forget \(id) (\(store.describe(id: id)) goes to the Trash)." : "Forget \(id) on this Mac."]
                if !options.keepFiles {
                    if !preview.removals.isEmpty || preview.keysTakenOut.isEmpty && preview.blocksTakenOut.isEmpty {
                        lines.append(preview.removals.isEmpty ? "No files AKit wrote are left there."
                                     : "Files AKit wrote go to the Trash: \(preview.removals.joined(separator: ", ")).")
                    }
                    if !preview.keysTakenOut.isEmpty {
                        lines.append("The keys AKit added come out of: \(preview.keysTakenOut.joined(separator: ", ")) (the project's own keys stay).")
                    }
                    if !preview.blocksTakenOut.isEmpty {
                        lines.append("AKit's block comes out of: \(preview.blocksTakenOut.joined(separator: ", ")) (the text around it stays).")
                    }
                    if !preview.keysLeft.isEmpty {
                        lines.append("AKit's keys stay in \(preview.keysLeft.joined(separator: ", ")): AKit can't read it as JSON, so take them out by hand.")
                    }
                    if !preview.blocksLeft.isEmpty {
                        lines.append("AKit's block stays in \(preview.blocksLeft.joined(separator: ", ")) (edited by hand, without a record, or a file AKit doesn't write); take it out by hand.")
                    }
                    if !preview.kept.isEmpty { lines.append("Kept (edited by hand): \(preview.kept.joined(separator: ", ")).") }
                }
                if let file = preview.excludeTakenOut { lines.append("AKit's block comes out of \(file.path) (local only).") }
                guard options.yes else { out((lines + [confirm]).joined(separator: "\n")); return 0 }
                try await ProjectForget.run(preview, keepFiles: options.keepFiles, brain: brain, home: env.homeDirectory, env: env, trash: trash)
                if preview.brainCopyLeft {
                    lines.append("The brain still has projects/\(id) from before this became a work Mac; remove it by hand: git -C \(brain.root.path) rm -r projects/\(id), then commit.")
                }
                out((lines + ["Done."]).joined(separator: "\n"))
            default:
                throw Failure(message: "Use: akit remove layer NAME | skill NAME [--from LAYER] | project [PROJECT|--home] [--keep-files]")
            }
        } catch let failure as BrainRemove.Failure {
            throw Failure(message: failure.message)
        } catch let failure as ProjectSetup.Failure {
            throw Failure(message: failure.message)
        }
        return 0
    }

    // MARK: - Answers

    struct Options {
        var brain: String?
        var json: Bool
        var answersFile: String?
        var layers: String?
        var targets: String?
        var set: [String]
        var unset: [String]
        var include: [String]
        var exclude: [String]
        var home: Bool
        var includeUnmanaged: Bool
        var yes: Bool
        var keepFiles: Bool
        var from: String?
        var repo: String?
        var skipHome: Bool
        var name: String?
        var localOnly: String?
    }

    private static func readAnswers(_ options: Options, id: String, brain: Brain, store: ProjectStore, cwd: URL,
                                    env: HarnessEnvironment, installedTargets: [String]) throws -> ProjectAnswers {
        if let file = options.answersFile {
            let url = resolve(file, cwd: cwd, env: env)
            do {
                return try JSONDecoder().decode(ProjectAnswers.self, from: Data(contentsOf: url))
            } catch {
                throw Failure(message: "Can't read answers from \(url.path): \(error.localizedDescription)")
            }
        }
        var answers = ProjectRecords.savedAnswers(id: id, in: store)
            ?? ProjectAnswers(layers: [], values: [:], targets: installedTargets)
        if let layers = options.layers { answers.layers = list(layers) }
        if let targets = options.targets {
            answers.targets = list(targets)
            for target in answers.targets where !ProjectAnswers.knownTargets.contains(target) {
                throw Failure(message: "Unknown target “\(target)” (\(ProjectAnswers.knownTargets.joined(separator: ", "))).")
            }
        }
        let fields = Dictionary(brain.layers.flatMap(\.fields).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for pair in options.set {
            guard let equals = pair.firstIndex(of: "=") else { throw Failure(message: "--set wants field=value, got “\(pair)”.") }
            let key = String(pair[..<equals]), raw = String(pair[pair.index(after: equals)...])
            guard let field = fields[key] else { throw Failure(message: "No layer has a field “\(key)”.") }
            switch field.kind {
            case .bool:
                guard let flag = ["true": true, "yes": true, "false": false, "no": false][raw.lowercased()] else {
                    throw Failure(message: "\(key) is a bool: use true or false.")
                }
                answers.values[key] = .bool(flag)
            case .multi:
                let items = list(raw)
                if let bad = items.first(where: { !field.options.contains($0) }) {
                    throw Failure(message: "“\(bad)” is not an option of \(key) (\(field.options.joined(separator: ", "))).")
                }
                answers.values[key] = .list(items)
            case .choice:
                guard field.options.contains(raw) else {
                    throw Failure(message: "“\(raw)” is not an option of \(key) (\(field.options.joined(separator: ", "))).")
                }
                answers.values[key] = .text(raw)
            case .text:
                answers.values[key] = .text(raw)
            }
        }
        for key in options.unset { answers.values[key] = nil }
        switch options.localOnly?.lowercased() {
        case nil: break
        case "yes", "true": answers.localOnly = true
        case "no", "false": answers.localOnly = false
        case "auto": answers.localOnly = nil
        case let other?: throw Failure(message: "--local-only takes yes, no or auto, got “\(other)”.")
        }
        return answers
    }

    // MARK: - Output

    static func planText(_ plan: ProjectSetup.Plan) -> String {
        var lines = ["Project \(plan.project.path) (\(plan.store.isLocal ? "saved locally" : "brain"): \(plan.store.describe(id: plan.id)))",
                     "Layers: \(plan.render.layers.isEmpty ? "none" : plan.render.layers.joined(separator: ", ")) · targets: \(plan.answers.targets.joined(separator: ", "))"]
        for error in plan.render.errors { lines.append("ERROR: \(error)") }
        for blocker in plan.blockers { lines.append("BLOCKED: \(blocker)") }
        for warning in plan.render.warnings { lines.append("warning: \(warning)") }
        for note in plan.notes { lines.append("note: \(note)") }
        let changed = plan.changes.filter { $0.kind != .same && $0.kind != .own }
        if changed.isEmpty { lines.append("No changes.") }
        for change in changed {
            var note = ""
            if change.kind == .update && change.replacesUnmanaged { note = "  (AKit didn't write it: skipped unless --include)" }
            if change.kind == .update && change.editedSinceRender { note = "  (edited by hand since the last render: skipped unless --include)" }
            if change.mergesJSON && [.create, .update].contains(change.kind) { note = "  (keys merged; the project's own keys stay; env and headers values masked)" }
            if change.block && [.create, .update].contains(change.kind) { note = "  (AKit's block between the akit:core markers; the text around it stays)" }
            lines.append("")
            lines.append("\(change.blockNote.map { "OFFERED (\($0); left alone unless --include)" } ?? label(change.kind)) \(change.path)\(note)")
            let new = change.kind == .remove || change.kind == .keepEdited ? "" : change.newText ?? ""
            if change.oldText != nil || change.newText != nil {
                lines += TextDiff.unified(TextDiff.lines(from: change.oldText ?? "", to: new))
            }
        }
        let own = plan.changes.filter { $0.kind == .own }.map(\.path)
        if !own.isEmpty {
            lines.append("\nThe project's own version (take the layers' with --include PATH): \(own.joined(separator: ", "))")
        }
        let same = plan.changes.count - changed.count - own.count
        if same > 0 { lines.append("\n\(same) file\(same == 1 ? "" : "s") unchanged.") }
        return lines.joined(separator: "\n")
    }

    /// `akit plan --json`: what `planText` shows, as data; every path but the unchanged ones,
    /// each changed one with its unified diff.
    static func planJSON(_ plan: ProjectSetup.Plan) -> String {
        struct Change: Encodable {
            let path: String, kind: String, layers: [String], replacesUnmanaged: Bool, editedSinceRender: Bool, mergesJSON: Bool, block: Bool
            let blockNote: String?, diff: [String]
        }
        struct Output: Encodable {
            let project: String, id: String, store: String, record: String, layers: [String], targets: [String], errors: [String]
            let blockers: [String], warnings: [String], notes: [String], canApply: Bool, changes: [Change], unchanged: Int
        }
        let changes = plan.changes.filter { $0.kind != .same }.map { change in
            let kind = switch change.kind {
            case .create: "create"
            case .update: "update"
            case .same: "same"
            case .remove: "remove"
            case .keepEdited: "keep-edited"
            case .suggest: "suggest"
            case .own: "own"
            }
            let new = change.kind == .remove || change.kind == .keepEdited ? "" : change.newText ?? ""
            let diff = change.kind != .own && (change.oldText != nil || change.newText != nil)
                ? TextDiff.unified(TextDiff.lines(from: change.oldText ?? "", to: new)) : []
            return Change(path: change.path, kind: kind, layers: change.layers, replacesUnmanaged: change.replacesUnmanaged,
                          editedSinceRender: change.editedSinceRender, mergesJSON: change.mergesJSON, block: change.block,
                          blockNote: change.blockNote, diff: diff)
        }
        return encode(Output(project: plan.project.path, id: plan.id, store: plan.store.isLocal ? "local" : "brain",
                             record: plan.store.describe(id: plan.id), layers: plan.render.layers, targets: plan.answers.targets,
                             errors: plan.render.errors, blockers: plan.blockers, warnings: plan.render.warnings, notes: plan.notes,
                             canApply: plan.canApply, changes: changes, unchanged: plan.changes.count - changes.count))
    }

    private static func label(_ kind: ProjectSetup.Change.Kind) -> String {
        switch kind {
        case .create: "NEW"
        case .update: "CHANGED"
        case .same: "SAME"
        case .remove: "REMOVE (to the Trash)"
        case .keepEdited: "KEEP (no longer rendered, but edited by hand)"
        case .suggest: "LAYERS CHANGED (the project's own file: kept unless --include)"
        case .own: "OWN"
        }
    }

    private static func outcomeText(_ outcome: ProjectSetup.Outcome, skipped: Set<String>, plan: ProjectSetup.Plan) -> String {
        var lines = ["", "Applied: \(outcome.written.count) written, \(outcome.removed.count) moved to the Trash."]
        if !skipped.isEmpty { lines.append("Skipped: \(skipped.sorted().joined(separator: ", "))") }
        if let backup = outcome.backup { lines.append("Backup: \(backup.path)") }
        lines += outcome.notes.map { "Note: \($0)" }
        let place = plan.store.isLocal ? "on this Mac only, in \(plan.store.describe(id: plan.id))" : "in the brain under \(plan.store.describe(id: plan.id))"
        lines.append(plan.id.hasPrefix("home/") ? "Saved \(place). Reload skills in your harness (e.g. /reload-skills)."
                     : plan.localOnly && plan.exclude != nil
                        ? "Answers saved \(place). The harness files stay out of git (local only): nothing to commit."
                        : "Answers saved \(place). Commit the harness files in the project.")
        return lines.joined(separator: "\n")
    }

    // MARK: - Helpers

    /// `2026-09-28 13:09` in local time, the same on every Mac whatever its locale.
    static func localMinute(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: date)
    }

    static func encode<T: Encodable>(_ value: T) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(value)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
    }

    static func list(_ text: String) -> [String] {
        text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    static func resolve(_ path: String, cwd: URL, env: HarnessEnvironment) -> URL {
        if path.hasPrefix("~") || path.hasPrefix("/") { return env.expand(path).standardizedFileURL }
        return cwd.appending(path: path).standardizedFileURL
    }

    /// `--brain DIR`, else the brain of `~/.akit/config.json`, else `~/.akit/registry`.
    static func brainRoot(_ options: Options, cwd: URL, env: HarnessEnvironment) throws -> URL {
        try options.brain.map { resolve($0, cwd: cwd, env: env) } ?? Brain.root(env: env)
    }

    /// `--project`: a folder gives its project id (as akit plan does); anything else is taken as an id.
    static func projectID(argument: String, cwd: URL, projectsRoot: URL, env: HarnessEnvironment) async -> String {
        let folder = resolve(argument, cwd: cwd, env: env)
        return FileWalk.isDirectory(folder) ? await ProjectRecords.projectID(for: folder, projectsRoot: projectsRoot, env: env) : argument
    }

    /// `--days`, `--top`, `--min-sessions`, `--min-days`: nil when not given.
    static func positiveNumber(_ text: String?, _ flag: String) throws -> Int? {
        guard let text else { return nil }
        guard let value = Int(text), value > 0 else { throw Failure(message: "\(flag) needs a whole number above 0.") }
        return value
    }

    /// `3 sessions`, `1 day`.
    static func count(_ n: Int, _ noun: String) -> String { "\(n) \(noun)\(n == 1 ? "" : "s")" }

    /// An owner kind as the text output says it.
    private static func ownerLabel(_ kind: String) -> String {
        switch kind {
        case SkillOwner.Kind.handInstalled.rawValue: "hand-installed"
        case SkillOwner.Kind.builtIn.rawValue: "built-in"
        default: kind
        }
    }

    /// Minimal argument reader: flags and `--key value` anywhere, positionals in order.
    struct Arguments {
        private var items: [String]
        init(_ items: [String]) { self.items = items }
        var isEmpty: Bool { items.isEmpty }

        mutating func flag(_ name: String) -> Bool {
            guard let index = items.firstIndex(of: name) else { return false }
            items.remove(at: index)
            return true
        }

        mutating func value(_ name: String) -> String? { values(name).last }

        /// A value never starts with `--`: `--session --debug` leaves `--session` for `finish` to refuse.
        mutating func values(_ name: String) -> [String] {
            var found: [String] = []
            while let index = items.firstIndex(of: name), index + 1 < items.count, !items[index + 1].hasPrefix("--") {
                found.append(items[index + 1])
                items.removeSubrange(index...index + 1)
            }
            return found
        }

        /// The next positional word, without taking it.
        var peek: String? { items.first { !$0.hasPrefix("--") } }

        mutating func positional() -> String? {
            guard let index = items.firstIndex(where: { !$0.hasPrefix("--") }) else { return nil }
            return items.remove(at: index)
        }

        func finish() throws {
            if let extra = items.first { throw Failure(message: "Unexpected “\(extra)”. Run akit --help.") }
        }
    }
}
