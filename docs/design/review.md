# AKit Review: AI review of merge requests

Status: 2026-10-15, built on branch `akit-review`; R53 (Debug… and the full log) built 2026-10-28; R54–R56 (log details, recall first, Markdown for the eye) built 2026-10-30; R57–R60 (AKit's own clone, setup commands, git before MCP) built 2026-11-01; R61 (old worktrees removed, restored on use) built 2026-11-02; R62 (Why Missed?) built 2026-11-02; R63 (a scenario's roles without YAML) built 2026-11-02; R64 (criteria from the text, no diff versions with a clone) built 2026-11-02; R65 (a new run takes the earlier worktree) built 2026-11-02; R66 (publish at once when the GitLab MCP server has no drafts) built 2026-11-02; R68 (causes, not symptoms: a checked trace on every finding) built 2026-11-20 on branch `review-trace`; R69 (a local review on Claude Code, read-only, no MCP) built 2026-11-25 on branch `review-claude`; R69k (GitHub's public code with `claude: github`) built 2026-11-25 on branch `review-claude-github`; R70 (written criteria only, the intended behaviour from the code, no empty list without `refuted`) built 2026-11-30 on branch `review-recall`; R71 (a stacked merge request's own diff, no upgrade-risk without a dependency change, every risk answered, packages in the pack) built 2026-11-30 on branch `review-stacked`; MCP change (R2, R3 revised, below) on branch
`review-mcp`. Grilled with the user on 2026-10-15 from a
research plan (Pi with the `github-copilot` provider, GitLab, Azure DevOps). The decisions
below are agreed. The user's employer allows both parts: Copilot from a third-party harness
(Pi) and AI comments in merge requests. Step 0 (facts on the work Mac) is still open: the code
was built against the public GitLab and Azure DevOps REST and Pi 1.0.4 on a personal Mac, and
`akit review check HOST` is the first fact to collect there. Context for a run (notes, links,
read-only context servers; GitHub issue #1) built 2026-10-22 on branch `review-context`, below.

Revised 2026-10-22 (branch `review-cleanup`, after an audit of the review): posted text names
no tool, only 🤖 (marker default `🤖`, no "AKit is an AI reviewer" line, the "looks fixed"
reply without AKit's name); the hidden line is `<!-- ai-review:v1 … -->` and the old
`akit-review:v1` is still read. The fingerprint drops the title (Findings, below). AC rows
don't count against a role's `max_findings`, so the matrix has a row per criterion. The
Feature scenario gets `bug-hunter` as a required role. 2026-11-09 (R67): stricter review: a `regressions` role (required in Feature, Bugfix and Dependency upgrade), a harder `bug-hunter` (10 findings, no drop for a missing triggering input), an adversarial check before an empty list, a "where it can break" list in the brief; missing acceptance criteria are never a gap or a finding. Mermaid diagrams of a run under One run.

Added 2026-11-20 (branch `review-trace`, the user's request: "it finds strange results and doesn't look for
the cause"): R68, every finding carries the path from its cause to its harm, AKit checks it against the code,
and a finding without one stays in AKit (section "Causes, not symptoms").

Added 2026-11-02 (branch `review-send-publish`): R66, publishing at once, after the user's
confirmation, when the GitLab MCP server has no draft notes (GitLab's own MCP server); the send
pass's reason for a request it skipped is shown.

Added 2026-11-06 (branch `review-tokens`, the user's request: "if a review already happened, don't call
GitLab's MCP"): `ReviewReuse`. Gather fetches the merge request's head with git first. The same head as
the newest earlier run of the merge request (same tracker, its work items), without Full review, when no
run of the merge request sent anything after those answers and they are under 24 hours old: no fetch
pass, its fetch answers are copied (the snapshot keeps their time). Otherwise the fetch pass reads only
the merge request, its versions, threads and drafts; the work items (when all were read), the user,
earlier merge requests and read links are copied from that run (answers holding this merge request's
data, failed calls and the model's prose never are). Linked merge requests read as before. The impact pass: when the earlier run's impact pass
searched for every boundary of this one, its uses and GitLab's answers are copied and checked again.
`run.json` `gatherReused` records it.

Revised 2026-11-06 (branch `review-tokens`): fewer tokens per run. The impact pass and a new
`overview` pass (the overview moved out of the brief) run in a side session forked from the brief,
so the roles' history holds neither GitLab's answers from other repositories nor the overview's
text; the roles read `consumers.md`. A role no longer re-opens a file the session already read.
Role definitions are no longer loaded as `--skill` too: the checklist is in the role's prompt.
R6 stands: the brief, the roles and the Pi steps share one session.

Added 2026-10-28 (branch `review-debug`): R53, debugging a run (section "Debugging a run").

Added 2026-10-25 (branch `review-linked-mrs`): R49–R52, one review of several linked merge
requests (a frontend and its API in other repositories) and "from commit" (section "Linked
merge requests and from commit").

Added 2026-10-24 (branch `review-impact-map`): R40–R48, a map of the change for the user and its
uses in other repositories, an overview with a flow diagram in the chosen language, the whole work item chain, found by the agent through GitLab's MCP server (section "Change map
and impact on other repositories").

Added 2026-10-23 (branch `review-branch-wi`): R39, the work item comes only from the source branch
(`SHOP-123450`); without one the review checks the code alone.

Added 2026-10-23 (branch `review-deferred`): R37, limits only alert and are 4× higher; R38, passes
reach MCP servers with deferred tools through `tool_search`.

Added 2026-10-23 (branch `review-log`): R36, the run's log for analysis and while it runs, model
choices from Pi's list, required fields marked, an empty fetch that says why (section "Decisions
(2026-10-23)").

Added 2026-10-23 (branch `review-czech`): R35, Czech comments only (section "Decisions
(2026-10-23)").

Added 2026-10-23 (branch `review-practices`): decisions R20–R34 from a research note on agentic code
review (section "Decisions (2026-10-23)"), built in four parts with a reviewer round each.

Added 2026-10-22 (branch `review-audit-2`): checks without a model (the quote in the file, a
person's open thread, inline only on changed lines, a secret scan, the size of the change; section
"Checks without a model"); four optional roles, `performance`, `concurrency`, `data-migrations`
and `observability`, with `architecture` optional in Feature (a role per pass costs credits; turn
it on when the change has a design question); the `nitpicks` switch is gone (`severity_threshold`
already keeps `nit` out; set it to `nit` to post them); the verifier runs in a session of its
own with the brief, not as a fork of the passes' session, so the roles' reasoning doesn't sway
it; and Pi steps and Pi flags (section "Pi steps", below).
A run can add the user's pi-subagents agents (`/run reviewer …`), prompt templates and skills
as passes after the roles, and extra Pi flags for the passes; `akit review pi` and New Review…
suggest what the user's Pi has. Checked on a real Pi 1.0.4: an extension command such as
`/run` doesn't finish in `pi -p` (Pi exits before the subagent; the extension's context goes
stale), and the `subagent` tool can run scripts, change agent settings and start agents with
bash and edit outside AKit's checks. So AKit runs a step itself: the agent's prompt and model,
the review's reading tools.

Built: step 1 (2026-10-15): module `AKitReview` with the project profile, the three levels
(`ReviewCatalog`, `ReviewResolver`, `run.json`), Gather from GitLab and Azure DevOps REST into a
scrubbed context pack, the worktree at `head_sha`, `akit review MR-URL`, `akit review config show`,
`akit review token`, `akit review check`. Two additions to the design: the profile's `checkout:`
(the local clone the worktree comes from) and the tracker's `url:` (Azure DevOps Server). The
roles and scenarios of step 5 ship built in (`ReviewBuiltIns`, source `built-in`) and are used
where there is no global one with the same id.

Built: step 2 (2026-10-15): `ReviewPasses` runs brief → roles → verifier in one Pi session
(`--session-id`, the verifier as `--fork` of it with its own model; since 2026-10-22 the verifier
has a session of its own), `akit-review.ts`
(`ReviewExtension`) with the two tools and the `tool_call` policy, the estimate and the cap, the
send log (purpose `review-<pass>`, the paths read), `akit review passes RUN`. Checked with a fake
Pi in tests and with real Pi 1.0.4 against a fake model server. Decisions made while building:

- **Credits** (R14): AKit's own unit, 1 credit = 1,000 tokens as Pi recorded them (input, cache
  writes, output); a cached read counts one tenth. Recorded numbers only. Step 0 checks how it
  lines up with the Copilot plan.
- **Sending policy**: a new origin `mergeRequest`. Revised 2026-10-16 at the user's request
  ("I only run Pi; Pi already has access to the model"): AKit runs Pi on the merge request as
  the user would, so any Pi destination may get it, on a work Mac too, without an allowed-list
  entry. Other harnesses may not. Masking before sending, the cap and the send log stay.
- **Role text**: every pass gets all of the run's role skills (`--skill`) and the same appended
  system prompt, so the session keeps one prompt cache; each role pass's prompt carries its
  checklist.
- **Verifier**: a session of its own since 2026-10-22 (before: a fork of the passes' session),
  so it doesn't inherit the roles' reasoning; prompted with the brief, the candidates and their
  snippets (`prompts/candidates.md`); one tool, `akit_submit_findings`, takes
  `findings` or `verdicts`.
- **Secret files**: Gather deletes them from AKit's own worktree, because `grep` and `find` read
  folders and the policy sees only the folder.
- **Anchors**: when a finding's evidence isn't within ±3 lines of its line but is on exactly one
  line of the file, AKit moves the anchor there.
- Pi reads stdin when it isn't a terminal: a pass's stdin is `/dev/null`.

Built: step 3 (2026-10-15): `ReviewPlanner` (the noise rules, positions from the diff hunks, the
scrubber, the summary draft, the rerun table), `ReviewWorkflow` (decisions with reasons, Move
Inline, Add Missed…, Send Drafts with a fresh read of the drafts and threads first),
`ReviewQuality` (labels and precision read from each run's `requests.json`), the Review screen
(sidebar group Work: the runs, the requests with the code around each anchor, Edit, Approve,
Reject with a reason, Only in AKit with Move Inline, the gaps, Send Drafts…, New Review…, Review
Settings… with the tokens and the profiles), `akit review show|approve|reject|inline|missed|post|quality`.
Decisions made while building:

- The hidden meta line also carries `th=`, a hash of the text AKit proposed: a rerun that would
  propose the same text leaves a draft the user edited alone.
- A suggestion block whose code the scrubber would change is left out of the draft.
- Labels are not a separate log: they are read from the runs' decisions. Error Analysis notes
  (origin `review`) are not written yet: notes there belong to agent sessions, and review's
  labels fit them only through the verifier's session; open.
- Gather and the passes run inside the app (one review at a time, Stop ends the pass); a run
  survives a quit as a folder, and Run Passes (or `akit review passes RUN`) runs it again.

Built: step 4 (2026-10-15): reruns by fingerprint end to end (a new run of the same merge
request sees the drafts the last one sent: same text → nothing, gone → delete), Discuss in Pi…
(`ReviewDiscuss`: `<run>/discuss.command` with `pi --fork` of the verifier's session, opened in
Orca, herdr or Terminal by `Launcher.openInteractive`; Make New Version turns what Pi submitted
into `findings.json` version N+1, keeps `findings-v<N>.json` and plans the requests again),
`akit review discuss|apply`. In a discussion, `verdicts` change findings by id and `findings`
add new ones (counted as confirmed: the developer was there); the discussion's tokens go into
`passes.json` and the send log when its version is made.

Built: step 5 (2026-10-15): Review → Roles, Scenarios (with the defaults) and Quality. The guide
`review.ru.md`, the Work group in the screens guide, the Review terms in the glossary. Changed
2026-12-14 (`agent-first.md`, AF12): the global level left the brain. Global roles are Manual
`review-*` skills in `~/.agents/skills`, scenarios and `review.yaml` sit in `~/.akit/local/review`;
Roles and Scenarios only show them (Open in editor, Show in Finder), and every change is an
`akit review role|scenario|defaults …` command or an edit of the file. Save…, Duplicate to
Project…, Reset to Brain, Add to Brain, New Role…, Write with AI…, Delete…, Link Skill, the
work-word warning (R17) and the brain commits are gone.

MCP change (2026-10-15, the user's decision after trying the first build): AKit keeps no GitLab or
Azure DevOps token and has no REST client. Pi connects to GitLab, Azure DevOps and the other
trackers with the MCP servers the user configured in Pi; AKit is the configuration that fits each
kind of merge request (roles, scenario checks, rules, models and thinking, which servers and tools)
and the guard around every call. In the user's words: AKit passes Pi what to call, with which
roles, tools and skills, what to check, in which context, with which guardrails and limits.
Built the same day:

- **Fetch pass** (Gather, R3): Pi (`-ne -e builtin:mcp -e builtin:codemode`, the user's
  `mcp.json`) reads the MR, versions, diffs, threads, the user's drafts, the signed-in user and
  the work items in codemode scripts. The extension saves every MCP answer in `<run>/mcp/calls/`
  (AKit masks secrets in it after the pass); AKit sorts them by shape (`ReviewMCPData`: GitLab's and Azure DevOps's
  JSON) and trusts the servers' answers, never the model's account. `akit_submit_context` takes
  what a server answers in prose. With a `checkout:` AKit makes the worktree and the diff with
  git (`base..head`), so no model carries the diff. Its own session; its credits count toward
  the cap; it goes through the sending policy like every pass.
- **MCP rules** (`ReviewMCPPolicy`, the same in `akit-review.ts`): a profile's `mcp:` names the
  servers (none = all), extra read patterns, the write patterns (default `*draft_note*`) and
  `in_passes` (the rules were tightened by the security review below).
  `--tools mcp__<server>__*` keeps other servers' tools out too. Every call, direct or from a
  codemode script, passes the extension's `tool_call` (verified with Pi 1.0.4).
- **Passes** read through MCP too when `in_passes` (default): codemode with reading tools only.
- **Send pass** (Send Drafts…, R4–R5): AKit writes the approved requests to
  `<run>/send/approved.json`; Pi creates, updates and deletes draft notes with the GitLab
  server's draft tools, reading the requests from `akit_approved_requests` in a script. The
  extension lets a write through only when it carries an unsent approved request word for word:
  the same action (create, update, delete by the tool's verb), the body, the draft id, the
  thread, the file and the line; each request once. It logs GitLab's answer per request in
  `<run>/send/log.jsonl`; AKit marks requests sent from that log, not from the model. Drafts to
  change and threads to reply in are checked against what the run's fetch pass read (a fresh
  read is a new run: Refresh from GitLab is gone). The send pass is never stopped by the cap.
  GitLab's own MCP server has no draft notes, only `save_merge_request_review` (R66): its
  comment methods carry a create request like a draft tool, but the extension lets them through
  only when the user confirmed Publish Now… (`AKIT_REVIEW_PUBLISH=1`); without it a matching
  call is blocked and logged with `needsPublish`, and Send Drafts… asks. A request the pass
  left without a log line shows the model's own line about it (`Pi: r1 — Not sent: …`).
- Pass environments keep the user's variables, so Pi's MCP servers find the `${VAR}` their
  `mcp.json` names; the model has no shell or environment tool. Since 2026-10-25 the passes and
  `akit review check` take the login shell's environment (as the MCP check does): AKit.app
  started from the Dock has none of `~/.zshrc`'s variables and not its PATH (`az`, `npx`), so
  a check passed in a terminal while a run in the app found no GitLab server.
- Azure DevOps MCP 2.x has one tool per area (`wit_work_item` with `action: get`, `repo_pull_request`,
  `wiki`, …); its server marks them read-only. AKit also knows their names (`knownReads`), so a
  Pi that doesn't pass the mark on doesn't block the work item. `*_write` tools stay blocked.
- GitLab's own MCP server (`/api/v4/mcp`, 2026-10-25 on the work Mac) answers in GraphQL's shape:
  camelCase keys, `{nodes, pageInfo}` lists, `gid://gitlab/...` ids, one part per `get_merge_request`
  call (`include: diffs|commits|discussions|notes|pipelines`) and no `diff_refs`. AKit reads such an
  answer as REST's (`GitLabJSON.restShape`, only answers with a `gid://gitlab/` id); the parts in it
  are the merge request's; the head is `diff_head_sha`, else the newest commit (base empty: the diff
  comes from the answers, no blame). It has no draft-note tools, so Send Drafts can't write through it.
- Pi cuts every MCP text answer over 20 KB in the middle for the model (`MCP_OUTPUT_MAX_BYTES`)
  and keeps the whole `CallToolResult` in the result's structured content (2026-10-26, `!7612` on
  the work Mac: the merge request with its diffs came as 20 415 cut characters, no JSON, so "no
  diff"). AKit reads the answers from that whole copy (`ReviewMCPCall.fullText`); an answer saved
  only cut counts in `ReviewMCPData.cut` and the no-diff error names it.
- Ask… and Add Note… (2026-10-25, the user's request): on each comment and on the whole review. A
  one-shot `pi -p` with Discuss in Pi…'s setup (`ReviewDiscuss.setup`) forks the conversation's last
  session (at first the verifier's); the thread is `<run>/conversation.jsonl`. A note may submit
  verdicts or findings (`passes/discuss-*.json`), applied as a new version with Discuss's rules;
  its tokens are logged as a `discuss` pass. A note can become a knowledge base proposal.
  `akit review ask RUN [--finding ID] (--question T | --note T)`.
- `akit review check [--project P]` and Review Settings… → **Check Servers** run
  `pi mcp list --json` and sort each tool (read, write drafts, blocked); never a server's
  command line, environment or headers. `akit review token` and the token blocks are gone.
- Checked end to end with real Pi 1.0.4, a fake model and a fake GitLab MCP server: fetch →
  passes → approve → send; in the send pass an altered text, another line, another draft, a
  second send, a published note and bulk publish were blocked, and only the three approved
  calls reached the server.

Local review (2026-10-16, the user's request: review a git workspace of herdr or Orca by its
path, showing the commit range or saying that only the diff is there):

- `ReviewLocal`: `inspect(path, base?)` reads the workspace's top folder, branch, HEAD, the base
  (`origin/HEAD`, `origin/main`, `origin/master`, `main`, `master`, never the branch itself; or
  `--base REF`, checked as a ref name), the commits `merge-base..HEAD` and the
  `git status --porcelain` lines. It says in one sentence what is there: N commits since the base
  (with the range), only the uncommitted changes, or nothing to review.
- Modes: `all` (default when both exist), `commits`, `uncommitted`. Uncommitted changes
  (untracked too, `.gitignore` honoured) become a snapshot commit on top of HEAD, made with a
  temporary index (`GIT_INDEX_FILE` + `add -A` + `write-tree` + `commit-tree`): the workspace's
  index, files and branches never change; the object stays dangling in the repository.
- The run: `ReviewRunSpec.local` (`ReviewLocalTarget`: path, branch, base ref, mode, base, head,
  commits, uncommitted files), `MergeRequestRef.local(repo)` (label `repo (local)`, run id
  `…-local`). Gather skips the fetch pass, makes the worktree from the workspace (Pi reads that
  copy, never the workspace) and the diff with git; `merge-request.md` holds the branch, the range
  and the commits. Files that usually hold secrets are left out of the diff in every review, with
  a gap. Work item numbers in the branch or commits are a gap ("A local review doesn't read the
  tracker"). The project profile is the one whose GitLab project is the `origin` remote or whose
  `checkout:` is this repository.
- No GitLab: no Send Drafts… (the button is hidden, `send` refuses, `post` says so); verdicts
  still count for quality. Deleting a run removes its worktree from the workspace it came from.
- `akit review local [PATH] [--base REF] [--what all|commits|uncommitted] [--show]` (PATH: the
  current folder, so `akit review local .` in an Orca or herdr terminal); New Review… →
  **Local Workspace** with Choose…, Base, What to review, the commits and the uncommitted files.

Finding the points (2026-10-24, the user's request: find the commits and points of a review by a
branch or commit name):

- `ReviewLocal.points(path, query)`: the branches, remote branches (without `origin/HEAD`), tags
  (an annotated tag gives its commit, the commit's author and date, its own message) and the last
  1,000 commits of all branches and HEAD (newest first), plus an older commit by an id start of
  4+ hex characters. Every word of the query must be in the name, the subject or the author, or
  start the id; any case. A filter (All, Branches with the remote ones, Tags, Commits; `--kind`)
  keeps one kind before the limit. Refs first (the most recent first, `creatordate`: a tag by its own date),
  then commits; at most 30. A tag on a tree or a blob is left out. New Review… clears the range
  while it reads a new Base or Head, so Start Review never takes the old one.
- Head: `inspect(path, base?, head?)`. A head other than the workspace's HEAD reviews
  `merge-base(head, base)..head` without the uncommitted changes (they belong to HEAD), so only
  **Commits only** is offered; the current branch by name is still HEAD. `ReviewLocalTarget.headRef`
  keeps it for Review Again….
- A ref the user types may hold `#` and `+` now (`feature/AB#41-total` was refused); still no
  leading `-`, no spaces, `:`, `?`, `*`, `[`, `\`, `{`, `}` or `..`.
- `akit review points [PATH] [--find TEXT] [--json]`, `akit review local --head REF`; New Review… →
  Local Workspace → **Find…** next to **Base** and the new **Head** opens a search sheet; a click
  puts the name (a commit: 12 characters of its id) into the field.

Context and extra servers (2026-10-22, GitHub issue #1 "Code review improvement - context for
review"; the user chose the three parts below):

- **Notes** (New Review… → **Context for this review**, `--note TEXT`, `--note-file PATH`): the
  user's own text for one run: what the change is for, what to focus on, decisions made. Kept in
  `run.json` (`notes`, secrets masked, at most 20,000 characters), written scrubbed to
  `context/notes.md`, and quoted in the system prompt of every pass (so the verifier and
  Discuss in Pi… have it too). It is trusted as instructions for focus only: the prompt says it
  doesn't change the rules, and the model still only returns findings. The brief starts from it
  and adds a "Focus" line.
- **Links** (New Review… → **Links**, one per line; `--link URL`, repeatable): https only, with a
  host, no user name or password, no secret-like query parameter (`sig`, `token`, `access_token`,
  `key`, `apikey`, `password`, `secret`, `code`, `signature`), at most 20 (`ReviewContext.links`).
  The fetch pass is told to
  read each link with a reading tool of the server that serves it, one link at a time, naming it
  first with `akit_reading_link` (a fetch-pass tool; it accepts only the run's links). The
  extension tags every MCP answer saved after it with that link (`ReviewMCPCall.link`) and its
  server (`ReviewMCPCall.server`, the longest-name split), and logs every call it blocks in
  `mcp/blocked.jsonl`. **`akit_reading_link` only labels the calls that follow it: it doesn't
  gate which pages or tools the model reads.** What may be read is decided by the MCP policy
  alone (the run's servers, the read allowlist). AKit files an answer under a link when the
  tag or the call's arguments name it, and writes `context/links.md`: the servers' answers per
  link (masked, 40k characters per link, 150k in all) or "Not read: <why>"; each unread link is a
  gap ("No MCP call of the fetch pass read it", "AKit blocked <tool>: <reason>", "<tool> failed")
  and is listed in `run.json` (`linksUnread`). The merge request's data (`ReviewMCPData`) comes
  only from the run's own servers (`ReviewMCPAccess.answeredByBase`), tagged or not: a GitLab
  thread read after a link was named still counts, and an answer of the merge request's shape
  stays out of the link's text; a context server's answer is never the merge request's data.
  Base-server calls stay tagged on purpose: Azure DevOps wiki pages and work items are read by
  the tracker's own (base) server. A local review runs a
  fetch pass only when it has links, with a links-only prompt (no GitLab reading, no
  `akit_submit_context`); if that pass fails, the links become one gap and the review goes on.
  Checked in tests with a fake Azure DevOps wiki answer (`wiki_get_page_content` reads by its
  second word), a Figma answer named by its arguments, a blocked Confluence write and a link no
  server read.
- **Context servers** (`ReviewMCPAccess.extraServers`): the profile's `mcp: extra_servers:` plus
  the run's choice (New Review… → **Extra servers**, the servers of `pi mcp list` that aren't the
  run's own, ticked per run; `--extra-server NAME`). They are added on top of `servers:` (or the
  default GitLab and tracker names), never replace them. A context server is there in the fetch
  pass, the brief, role and verifier passes and Discuss in Pi…, and only reads: its tools pass the
  same read allowlist (reading verb, `readOnlyHint`, `read:` patterns, the forbidden words), and a
  writing verb is blocked even when it matches `write:` (`ReviewMCPPolicy.kind` and
  `akit-review.ts` v6, the same rule). The send pass never gets one: its `--tools` has only the
  base patterns and its `AKIT_REVIEW_MCP` has no `extraServers`. A server the defaults or
  `servers:` already allow keeps its role (writes in Send Drafts included); `config show` and
  `check` warn about such an `extra_servers` entry. `--tools` gets `mcp__<server>__*` for each
  context server (`toolPatterns`) in the other passes. `run.json` records
  `mcpServers`: each server (or default name pattern) with its source (`built-in`, `project`,
  `run`) and whether it is read only. Browser, file-system and fetch-type servers (names with the
  words `browser`, `chrome`, `file`, `fs`, `http`, … or the parts `fetch`, `web`, `crawl`,
  `browser`, `puppeteer`, `playwright`, `firecrawl`, `tavily`, `exa`, `jina`, `brightdata`,
  `filesystem` anywhere) are never ticked by default;
  ticking one shows a warning (`ReviewMCPAccess.warning`), `config show` marks it with "!".
  Review Settings… → **Check Servers** with a profile in **Rules of** shows a **Context server**
  checkbox for each other server; **Save Extra Servers…** changes only the `extra_servers` line of
  the profile's `mcp:` (block, one-line flow, or a new block; a trailing comment and CRLF line
  ends stay; the parsed profile must stay the same except `extra_servers`), shows the diff, then writes
  (`ReviewConfigEditor.extraServers`, kind `profile`). Not done: a context server per link
  (the model picks the server by the link's site); a fetch pass for a local review with context
  servers but no links (the passes read through them anyway when `in_passes`).

Security review of the MCP change (2026-10-15), fixed the same day:

- Servers: without `servers:` a run uses only Pi servers named like `gitlab`, `azure`,
  `devops` or `ado` (and `--tools` keeps only theirs), never a browser, file or fetch server.
- Reading is an allowlist: a reading verb as the first word or the second after a namespace
  (`get_merge_request`, `wit_get_work_item`), a server's read-only hint, `mr_discussions`, or
  the profile's `read:`; `publish`, `submit`, `approve`, `vote`, `resolve`, `rebase` anywhere in
  a name block it in every pass.
- Writes are checked by field, not by value: only known arguments (project, merge request
  number, body, draft, thread, position with its known fields); the project and number must be
  the run's (`mr` in each approved request), every other argument (`resolve_discussion`, a
  second text field) blocks the call; the verb comes from the tool's own name.
- `akit_submit_context` is the model's account: it may give the merge request and diffs for the
  context, never the user, the threads or the drafts that decide what AKit may change.
- Commit ids from MCP answers must be hex; the target branch must be a plain branch name and is
  fetched as `refs/heads/<name>` without a destination.
- A server is the longest allowed name before `__`, so `gitlab__x` is not `gitlab`.
- Checked again with real Pi: `resolve_discussion`, a reply into another thread, a second text
  field, another MR or project, an extra position field, a decoy delete argument and another
  server were blocked, each with its reason; the exact calls went through.

Review round (2026-10-15, code review of the branch), fixed:

- The path policy refuses paths that start with `~`, `@` or `file:` (Pi expands them itself),
  `find` patterns that leave the folder, and more secret files (`.npmrc`, `.netrc`,
  `.git-credentials`, `id_*`, `*.p12`, …). A pass reads only the worktree and `context/`,
  `roles/`, `prompts/` of the run: never `gitlab/` or `tracker/` (raw, unscrubbed).
- AKit's own reads of worktree files (snippets, anchors, the screen) don't follow a symlink
  out of the worktree and are masked.
- What a run keeps from MCP servers is masked on disk (`ReviewMask`, 2026-10-16): the saved
  answers (`mcp/calls/`) and the send log after each pass and when AKit opens a run (Discuss
  in Pi… saves answers too), the pass streams (`passes/*.jsonl`) line by line as Pi writes
  them. Only string values change (`SecretFilter.masked`, the Scrubber's token shapes and
  passwords, plus whole private-key blocks), JSON stays JSON and a text keeps its lines, so
  diffs keep their line numbers; files without a secret stay byte for byte. Pi's own session
  files in `sessions/` stay as Pi wrote them.
- Tokens: one Keychain account per exact `https://host[:port]` (Azure DevOps: per collection
  address), https only, no redirects. They are now written and read in-process
  (`ReviewKeychain`), not through `/usr/bin/security`, so another program gets a Keychain
  prompt instead of the token. Gather commands (they run the merge request's code) and passes
  get a minimal environment without GitLab or Azure DevOps variables.
- A thread is AKit's only when the token's user started it with AKit's line; "looks fixed" is
  proposed once per thread and only when no finding of the run has the fingerprint.
- Model text can't open or close an HTML comment, the meta line is read from the end, and a
  discussion's finding takes a role of the run only.
- Send Drafts sends only the requests the sheet showed, with the text it showed; after a send
  the snapshot learns GitLab's drafts, and sent requests stay on the list after a replan.
- Diff positions after hunks that only add or only remove lines.

## What and why

The user reviews GitLab merge requests at work. An agent can read the change first, check it
against the work item (Azure DevOps) and propose comments. The user checks every comment, and
only then do the comments reach GitLab, as drafts in the user's own pending review.

Public numbers say that most AI review comments are noise: in a study of 31,073 CodeRabbit
comments (Lin et al., arXiv:2607.03316) 36.4 % were accepted and 56.3 % rejected; RevMate
(arXiv:2411.07091) saw 7–8 % accepted. Quality falls fast as the diff grows, and many false
positives come from missing context. So the design aims at precision, not recall: a verifier
pass, a hard cap on inline comments, and explicit **context gaps** instead of guesses.

Revised on 2026-10-30 (R55): precision is the job of the posting rules, not of the roles. With
light models a precision-first prompt gave empty reviews, so the roles now report every potential
problem with its severity and an honest confidence, the verifier rejects only what the code
disproves, and the developer sees the rest in AKit; GitLab still gets only confident findings of
`medium` or more.

The rule that shapes everything: **the model only reads and returns structured findings.**
Everything that writes, dedupes, marks or limits is deterministic Swift code in AKit. That keeps
the agent harmless against prompt injection from MR text, makes reruns idempotent and makes
the harness replaceable (Pi now, Claude Code later).

## Decisions (2026-10-15)

| # | Question | Decision |
|---|---|---|
| R1 | Where does it live? | A new module `AKitReview` in AKit. It depends on `AKitLab` and `AKitFoundation`, not the other way. Work configuration lives only in `~/.akit/local/review/` |
| R2 | Who writes to GitLab? | (revised 2026-10-15) Pi, through the user's GitLab MCP server, in a send pass that only carries out approved requests: the extension blocks every write that isn't an approved request word for word. AKit keeps no token. (Was: only AKit, through REST, with a Keychain token) |
| R3 | How does the agent read GitLab and Azure DevOps? | (revised 2026-10-15) Through the MCP servers configured in Pi, reading tools only: the fetch pass reads the MR and work items, and AKit builds the context pack from the servers' saved answers; the passes may read more (`in_passes`). (Was: it doesn't; AKit fetched everything by REST) |
| R4 | When does AKit write? | Only after the user approves each request on the Review screen (or `akit review post RUN --yes`). Not one request goes out unapproved, deletes and updates included |
| R5 | What does AKit write? | Draft notes. The user publishes them in GitLab with **Submit review**, together with their own comments. AKit never calls `bulk_publish` or publishes a draft. (Amended 2026-11-02 by R66: when the GitLab MCP server has no draft notes, the approved comments are published at once, after the user's explicit confirmation) |
| R6 | Who orchestrates the passes? | AKit (Swift). Brief → roles → verifier, one after another **in one Pi session**, so later passes see the earlier ones and findings stay linked. Parallel fan-out only later, for big MRs. Revised 2026-10-22: the verifier has a session of its own with the brief and every role's limits in its prompt, so the roles' reasoning doesn't sway it |
| R7 | Interactive work | After a run, **Discuss in Pi…** opens an interactive Pi in a terminal (herdr, Orca) as `pi --fork <verifier session>`: the brief, the candidates and the verifier's checks (since 2026-10-22 not the roles' reasoning), the run's sessions unchanged |
| R8 | First scenarios | Feature, Bugfix, Dependency upgrade. The user picks the scenario; the classifier comes later |
| R9 | What is a role? | One `SKILL.md` with review fields in its frontmatter. Since AF12 (2026-12-14) a global role is a Manual skill `~/.agents/skills/review-<id>`, where the harnesses read it too; scenarios are YAML in `~/.akit/local/review/scenarios` (before: both in the brain layer `review`). A pass gets the role's checklist in its prompt |
| R10 | How configurable? | Everything, on three levels: global → project profile → one run. The resolved `ReviewRunSpec` is saved in the run folder |
| R11 | Knowledge base | v1 reads markdown folders the project profile lists. A full KB (agent proposals in an inbox, linter) is a separate design, after the context gaps show what is missing. 2026-10-25: that design is `knowledge.md`; a knowledge base gives a review only a **card** (K18, `context/knowledge-card.md`: the systems the change touches, their relations and neighbours, one line each, untrusted text, scrubbed), within `knowledge_budget` (default 8000 tokens). The profile names the base with `knowledge_base:` (a world or a path; Review Settings… → Knowledge base), a run with `--knowledge-base` / `--knowledge-budget`; a `knowledge:` folder that is a base gives only its card, never its notes or `inbox/`. For the rest the review passes get `akit_kb_search` / `akit_kb_show` (extension v13), only when the run has a base and an akit to run; without one the passes' tools are those of v12 |
| R12 | Reruns | By fingerprint, without the role in it (rules below). Every change to an earlier draft is a request to approve. Threads resolved by a person are never raised again. AKit never touches other people's threads |
| R13 | Noise | ≤ 7 inline drafts, severity ≥ medium, confidence ≥ 0.8; questions, gaps and the AC matrix go to one summary draft; the rest stays in AKit |
| R14 | Models | One model for the brief and the roles (one prompt cache), a strong model for the verifier, which gets only the candidates and their snippets. A cap per run, 150 credits by default (600 since R37, and it only alerts) |
| R15 | Agent tools | `read`, `grep`, `find`, `ls` and the `akit_*` tools. No `bash`, no `write`. Paths limited to the worktree and the run folder; secret patterns blocked. Git history and test output come from Gather |
| R16 | Quality | v1: the user's verdict on each finding at approval, with a reason tag, goes to Error Analysis. Sync of outcomes from GitLab comes later |
| R17 | Brain edits from the work Mac | Dropped 2026-12-14 (AF12): review writes nothing to the brain, so there is no work-word warning |
| R18 | Order | Before wave 1 of `README.md` (layer evals on JS/TS; void since 2026-12-14, when layer evals were removed by the module review) |
| R19 | Docs | An in-app guide `review.ru.md` describes how review works; each screen step updates it in the same commit (see Guide) |

Rejected on the way: the agent writing through GitLab MCP *unguarded* (no protection against
injection; now it writes only approved requests word for word, checked by the extension); AKit's
own REST clients and tokens (first build; the user wants Pi's MCP servers as the one way to the
work systems); orchestration in a Pi
extension (Pi only, no tests, the budget and send log written again in TypeScript); three
model tiers (switching models in one session loses the prompt cache); the role in the
fingerprint (one problem from two roles would become two comments).

## Decisions (2026-10-23): practices from Anthropic, OpenAI and Uber

Grilled with the user on 2026-10-23 from a research note on agentic code review in 2025–2026
(Anthropic's `code-review` plugin and Code Review, OpenAI's Codex review, Uber uReview, the
CodeRabbit field study). Built on branch `review-practices` in four parts: (a) R20–R26, R29;
(b) R27, R30, R33, R34; (c) R28, R31; (d) R32.

| # | Question | Decision |
|---|---|---|
| R20 | Where do review rules come from? | Built into AKit and generic for any project. A review doesn't read the repository's `AGENTS.md`, `CLAUDE.md` or `REVIEW.md` (Pi keeps `--no-context-files`); the project profile adds its own. Anthropic's false-positive list joins the built-in "never comment on" rules: issues from before the MR, rules silenced with `eslint-disable` / `@ts-ignore` / `swiftlint:disable`, and intended changes of behaviour |
| R21 | Language rules | One built-in rule set, TS/JS with React, on when the diff has `.ts`, `.tsx`, `.js`, `.jsx`, `.mjs` or `.cjs` files. Each rule has a level and a safe path. No other languages |
| R22 | MCP servers in the passes | The roles get every MCP server of the user's Pi, reading tools only (the extension's write guard is unchanged). The built-in rules say which server is for what: documentation servers (context7) when the behaviour of a framework, a library or a tool is in doubt, GitLab for merge requests and their history, Azure DevOps for work items. `access.in_passes` can still narrow the list. A server reached only this way (an *open* server; `mcp: all_servers`, default true, a toggle in Review Settings…) is stricter than the run's own: a tool runs only when its server marks it read-only, when it is a known exact read (context7's `resolve-library-id`, `query-docs`), or when its name starts with a reading verb and no word anywhere in it acts (`execute`, `run`, `query`, `create`, `send`, …); its arguments are at most 300 characters each and have no line break, so code of the change can't leave through a search box; secret stores, databases and cloud consoles count as risky (named only). Found by the review of part (a): the reading-verb rule alone let `execute_query` and `get_or_create_*` through |
| R23 | Issues from before the MR | A finding gets `preExisting: true` when the problem is already there at the base commit. It never goes to GitLab, not even to the summary; the Review screen lists it under "Before this MR". Move Inline still works |
| R24 | Confidence | Anthropic's rubric, on the 0–1 scale, in the role and verifier prompts: it says whether the problem is real, also for an issue from before the MR (that one gets `preExisting`, not a low score): 0 a false positive, 0.25 couldn't verify, 0.5 real but minor, 0.75 verified and will happen in practice, 1 certain. `confirmed` needs ≥ 0.75; the posting threshold stays 0.8 |
| R25 | The verifier's model | `models.verifier` is required: without it New Review… keeps Start Review off and `akit review` stops with a hint (`--verifier-model`) before a run folder exists. No automatic choice. Runs made before (spec version 1) keep their old verifier |
| R26 | How many drafts | `max_inline: 5` and a new `max_inline_medium: 3`; critical and high first. The rest stay one line each in the summary |
| R27 | Before the passes | Gather reads the draft status, the latest pipeline and earlier AKit runs on the same head SHA. If any of these holds, one question before money is spent, like the size question. Triviality isn't judged |
| R28 | Reruns | With an earlier run of the MR, the roles look only at the lines changed between the last reviewed head and the new one, and earlier findings are checked for "fixed". The 4th run asks whether to talk about the approach instead. **Full review** reads the whole MR again. After the review of part (c): a carried finding keeps every fingerprint it ever had (drafts and threads of any earlier run match); a role that finds an earlier problem again takes its fingerprints over; earlier findings not carried (questions, merged, rejected) keep their threads from "Looks fixed" while their lines didn't change (`rerun-kept.json`); a deleted or renamed file is a whole-file change; only a rejection noted "fixed" counts as fixed; Move Inline carries over; Discuss findings are not filtered; the kept fingerprints pass from run to run; a run whose newest earlier run is on the same head is a full review (the user asked for this commit again); without the earlier findings the run reviews the whole MR, with a gap |
| R29 | Rules off the changed lines | Unchanged: findings off the changed lines go to the summary; issues from before the MR follow R23 |
| R30 | History | Gather writes `history.md`: `git log` and `git blame` of the changed lines (local, no network) and people's threads in the last merged MRs that touched the same files (GitLab MCP). A new optional role `history`: an old bug coming back, or what people already asked for in these files. After the review of part (b): a past merge request's threads count only when the fetch pass read it as merged in this project; an answer about `!N` of another project, or a past merge request's diff, never becomes this merge request's data; draft and pipeline come only from calls about this merge request, and the pipeline concern only for the head commit; blame runs once per file with `--no-textconv` and a 90 s budget, and notes are quoted |
| R31 | Outcomes | Each rerun and a **Sync Outcomes** button read the threads with AKit's hidden line: anchor changed → `fixed`; resolved without a change → `dismissed`; the author's reply is shown as text; merged with no reaction → `ignored`. The Review screen shows the share accepted by role and model. After review: a run's own findings say "still there" only for its own head (a sync after a push sees the fix), AKit's "Looks fixed" reply counts as fixed, outcomes keep the time of their data (an older re-plan never overwrites a newer sync), a sync without threads changes nothing, and the sync pass reads GitLab only with a small limit of its own |
| R32 | Eval set | **Add to Eval Set** on a run or a finding records the MR, its head SHA and the expected findings (or "clean"). Running the set through Lab is a later step; its planned base, Lab's control tasks, was removed 2026-12-14 by the module review, so how the set runs is open. Built: `~/.akit/local/review/eval-set.json` (`ReviewEvalSet`), one case per merge request and head; the run menu Add to Eval Set (approved findings, or clean), Expect in Eval Set on a held-back finding, the list with Remove on the Quality page, `akit review eval [list|add|remove]` |
| R33 | Modes | Chosen by the kind of run, no new choice: a colleague's MR uses the posting rules above; the user's own MR or a local review also posts `low` and has a higher limit. A built-in scenario `security` next to Feature and Bugfix |
| R34 | AI-written merge requests | The brief writes a personal risk map for the user, never posted: risk areas, whether the MR shows proof that it was tested, signs of slop. Slop in the code (a duplicated helper, a test of a mock, a swallowed error) is an ordinary finding of `tests` or `bug-hunter` |
| R35 | The comments' language | Asked by the user later on 2026-10-23: only Czech goes to GitLab. `posting: language` (default `cs`) tells the passes, the verifier and Discuss to write titles, reasons, notes and gaps in it; AKit's own words in a draft (the header, the summary, "Looks fixed") are Czech; Gather's own gaps stay out of the summary (they are English and about this Mac). Send checks each draft's text with Apple's language recognizer (code, links, markup and AKit's header line left out; Slovak counts only with letters only Czech has) and refuses one that isn't Czech; the Review screen warns on its card. Translate only shows a translation: Send always takes the original |
| R36 | Seeing what a run does | Asked by the user on 2026-10-23. While a run goes, **Details** under the status bar shows a live log: each pass's start and end (credits, time, tokens) and, indented, what the pass does now from Pi's events (files read, MCP tools by name, the model's answers with tokens, findings submitted, failures); never MCP arguments or answers. In a terminal the CLI prints the same lines to stderr at once; piped, only the steps. After it, **Log…** (`ReviewRunLog`, `akit review log RUN [--json]`) shows each pass's model, thinking, time, tokens, credits, files, MCP calls and blocked calls, its Pi session file, and what each role's findings became; **Copy for Analysis** gives it as Markdown without secrets, MCP arguments (work data) or answers. Model fields of New Review… are lists of `pi --list-models` with **Other…** to type one; Add Missed… picks a file of the change or Other…; required fields have a red asterisk. A fetch pass that read no merge request says which tools Pi called, what AKit blocked, which servers answered that the run doesn't use, and which server names the run looks for |
| R54 | Details in the log | Asked by the user on 2026-10-30: the live log should be detailed, not only titles. Each line of the live log may carry details after a record separator (`ReviewLive`): a call's arguments as JSON or the `codemode` script, a tool's answer (a new line "↳ tool answered · N chars"), the model's thinking and text, the submitted findings with severity, place, confidence and why. Masked and cut in the middle at 8000 characters. The app opens them under the line with a chevron; **Expand All** keeps all open and is remembered; **Open Log Window** shows the log large. **Log…** shows the selected pass's steps the same way, read from the saved `passes/<name>.jsonl`. The terminal prints titles only; Copy for Analysis stays without arguments and answers. This revises R36's "never MCP arguments or answers" for the screen only |
| R55 | Recall first, a severity on every finding | Asked by the user on 2026-10-30: a light model found nothing. The system prompt (version 5) makes the roles strict and recall-first: assume problems, check every entity the change adds or touches in four steps (contracts; the entity: is it needed, does its name say what it does, does it live where it claims; separation of concerns: business rules in UI, UI or I/O in the domain, dependency direction; behaviour), report uncertain findings with a low confidence instead of dropping them. A misleading name is a finding (medium), naming taste is not. The verifier confirms from confidence 0.5 and rejects only disproven findings. Built-in roles: `min_severity: low`, 6 findings (contracts 8, observability and history 4); `architecture` is required in Feature. The posting thresholds don't change. Only in AKit lists findings worst first, with a coloured severity tag and the why. After the review of this change: one confidence scale for roles and verifier, a likely but unverified problem is a confirmed finding with low confidence (not a question), at most one question per role, questions below the severity threshold stay in AKit, and a role's limit keeps its worst findings |
| R56 | Markdown for the eye | Asked by the user on 2026-10-30: comment and summary texts showed raw Markdown. `MarkdownBlock` (AKitFoundation) splits Markdown into headings, paragraphs, lists, tables, code (a `suggestion` block shows as **Suggested change**), quotes, rules and `<sub>` lines, drops HTML comments; `MarkdownText` draws them with inline bold, code and http(s) links. Used by request cards, Ask… answers, Debug… and the Lab review texts; Edit still shows the Markdown |
| R57 | AKit's own clone | Asked by the user on 2026-11-01: a run without `checkout:` read only the diff, and the passes searched GitLab for what a clone holds. Without `checkout:` AKit clones the project once into `~/.akit/local/review/repos/<host>/<path>` (`git clone --no-checkout`, SSH then HTTPS with no prompt, `clone_url:` overrides, `clone: false` turns it off) and fetches every branch and `refs/merge-requests/<iid>/head` (into `refs/akit/mr/<iid>`) before each run, one git operation per clone at a time. The run's worktree is on a branch `akit-review/<run>`; Delete removes the worktree, deletes the branch and prunes the clone. Linked merge requests get their project's clone the same way. `run.json` `repository` says which clone and branch |
| R58 | Setup commands | Asked by the user on 2026-11-01. `setup:` of the profile (command lines, or `{ name, run, timeout_s }`, 15 minutes each by default; Review Settings… → Repository and setup) and the run's own (New Review… → Setup commands for this run, `--setup`) run in the worktree one after another before history, `gather:` and the passes, with the same small environment as `gather:`. The first failure stops the rest and is a `setup` gap; `context/setup.md` has each command's status and a failure's tail, `<run>/setup/<name>.log` the whole masked log |
| R59 | Git before MCP | The clone answers before the fetch pass (`ReviewRepository.plan`): the head, the merge base with the default branch, the changed files and the earlier merge requests that changed them (GitLab's `See merge request group/project!N` in the first-parent log, 3 per file, 10 in all). The fetch pass then reads neither the diff versions nor the diffs (R64), and reads only those earlier merge requests' threads instead of searching. When GitLab gives no full diff refs, Gather takes the head from git and the base from the merge base with the target branch. `history.md` lists the earlier merge requests per file |
| R60 | Fewer empty gaps | From the gaps of a work-Mac run (2026-11-01): `tests.md` lists the test files that belong to the changed files by name, and the changed files without one; a work item lists its attachments and the images in its texts (AKit reads text only), so no role looks for them; a missing work item without `tracker:` says to add the tracker's project (an Azure DevOps server can't pick one); a missing tool for the user's own draft notes is not a gap |
| R61 | Old worktrees go, and come back on use | Asked by the user on 2026-11-02: worktrees with installed packages filled the disk. A run whose own files (run.json, status, findings, requests, the conversation) didn't change for 14 days loses its worktrees and their `akit-review/…` branches (`ReviewCleanup`); `worktree-removed.json` records what went and its size. AKit checks at launch and every 6 hours, never the run it works on or the one on screen; `akit review prune [--days N] [--yes] [--json]` does it by hand. The passes, Ask… and Discuss in Pi… restore first (fetch, worktree at the run's commit on the same branch, setup commands); Restore Files and `akit review restore RUN` do it at once. A failed restore is a line in the log and in the banner; the run goes on with the diff alone. AKit's clones in `repos/` stay: they hold no checkout |
| R62 | Why Missed?: why the review didn't find what the developer found | Asked by the user on 2026-11-02: ask about a missed change and get a chat answer to improve the review. Each item of Add Missed… has Why Missed? (also Add and Ask Why in the sheet, `akit review why-missed RUN MISSED [--question TEXT] [--json]`). AKit first traces the item without a model (`ReviewWhyMissed.trace`): whether the file and line are in the change, path rules that ignore files, which passes opened the file, what each role submitted in it (within 10 lines first) and what became of it (dropped before the verifier, folded, the verifier's verdict, the plan's place and reason). Then one Pi with the run's verifier model reads the trace, `debug/full-log.md`, the context pack, the roles' rules and the worktree (reading tools only, no MCP; the pass is named `debug-why-N`, so the extension's read-only guard applies) and answers: the cause with a quote, and one to three changes, a role rule ready to paste first. Follow-up questions in a chat under the item fork the item's last good answer. It changes no finding and sends nothing to GitLab; the chat is `<run>/why-missed/chat.jsonl`, the send log purpose `review-why-missed`; the run's own numbers (passes.json) stay those of the review |
| R63 | A scenario's roles without YAML | Asked by the user on 2026-11-02: a new role ran in no scenario, adding it meant remembering the YAML, and a scenario naming it as `review-<id>` stopped the run ("There is no role"). Scenarios: a Roles box in run order (Add Role, Required / Optional, ↑ ↓, ×; a triangle for a role missing at this level). Roles: a Scenarios row (chips, `?` = optional, × takes it out) with Add to Scenario; each shows the scenario's diff first. `akit review scenario add-role|remove-role|move-role ID ROLE [--optional] [--up|--down]` (`ReviewScenarioRoles`). A scenario may name a role by its skill name `review-<id>`. Turned-on optional roles run in the scenario's order, not at random. A save naming a role that only a project has says which project |
| R64 | Criteria from the text, no diff versions with a clone | Asked by the user on 2026-11-02 after a work-Mac run: with AKit's clone the fetch pass still asked for the diff versions, GitLab's own MCP server has no tool for them, and the run showed a gap although git had the whole diff from the merge base. With a clone the fetch pass now asks for nothing about the diff and reports no gap for it; without one the versions are optional (Gather takes the refs from the merge request or git). Acceptance criteria: the work item's field is often empty, but the item's description, its comments or its parents say what the change must do. `work-items.md` says so for an empty field, the brief and the `requirements` role take the criteria from those texts and name where each comes from, and Gather reports a criteria gap only when a named item and its parents have no text (related items don't count; `ReviewGather.withoutCriteria`). A linked merge request's fetch pass no longer gets the main clone's plan: it reads its own diff |
| R65 | A new run takes the earlier worktree | Asked by the user on 2026-11-02: Review Again… made a new worktree each time, with its setup from scratch. A new run of a merge request takes the worktree of the newest earlier run of it from the same clone (`ReviewWorktreeReuse`): `git worktree move` into the new run, the branch renamed to `akit-review/<new run>`, then `git pull --ff-only origin <source branch>`; when the pull fails (a rewritten branch, a conflict, local changes) `git reset --hard origin/<source branch>`; last, always `git reset --hard` to the head GitLab named (a pull keeps local edits of tracked files; the branch may have moved on since). Git hooks are off for these commands, and they run one at a time per clone. Secret files are removed again. A Discuss in Pi… session open on the earlier run is not detected: its folder moves. A worktree that can't reach the head is removed and Gather makes a new one; so does a failed move. A run that gathers or runs passes (status changed in the last 3 hours) keeps its worktree. The earlier run gets `worktree-removed.json` with `movedTo`; its banner names the newer run, and Ask…, Discuss in Pi…, Run Passes and Restore Files make it a worktree of its own (R61). `run.json` `repository.reusedFrom` names the run the worktree came from. Linked merge requests still get their own worktrees. Local reviews are not changed |
| R66 | Publish at once when the server has no drafts | Asked by the user on 2026-11-02 after a work-Mac run: GitLab's own MCP server (GitLab 19.4+) has no draft-note tool, only `save_merge_request_review` (and `save_note`); the send pass found no draft tool, wrote "r1 — Not sent: …" and AKit showed only "The send pass didn't send it." glab isn't there and shouldn't be needed. Decision: when the GitLab MCP server has no drafts, the comments are published right away, after an explicit confirmation. The policy (`ReviewMCPPolicy.kind`, `mcpKind` in `akit-review.ts` v15) has a kind `publish` for the exact name `save_merge_request_review` on one of the run's own servers (never a context or open server, never a read, blocked outside the send pass). Only the methods `create_note`, `create_diff_note` and `reply_discussion`; `approve`, `unapprove`, `resolve_discussion`, `submit_review`, `post_duo_review` and a missing method are always blocked, `save_note` stays blocked, the forbidden words stay. A call matches an approved create request by meaning: `project_id` one of the request's projects, `merge_request_iid`, `body` word for word, and the method the request needs (`reply_discussion` with its `discussion_id`; `create_diff_note` with `old_path`, `new_path`, `old_line`, `new_line` from its position, a line it lacks absent; else `create_note`); any other argument (`url`, `internal`, `resolved`, `comments`, `sha`, …) blocks; an update or a delete (they touch drafts) never matches; each request once. Two steps: Send Drafts… asks the model to call the tool anyway when there is no draft tool; the extension blocks the matching call, logs `{request, needsPublish: true}` in `send/log.jsonl` and tells the model not to retry. The report lists those requests (`needsPublish`, unsent), the sheet says "N can't be drafts: your GitLab MCP server has no draft notes." and **Publish Now…** asks "Publish N comments to GitLab now?"; **Publish** sends the same requests again with `publish: true` (`AKIT_REVIEW_PUBLISH=1`, a prompt that says the comments go live; draft tools, when present, still come first). AKit remembers the host in `~/.akit/local/review/publish-hosts.json`; next time the sheet opens as "Publish N comments to GitLab?" with **Publish** (that click is the confirmation) and **Try Drafts Again**, which forgets the host. A published comment is `sent.published` with GitLab's note id when the answer has one, and is no draft in the snapshot. `akit review post RUN --yes --publish [--json]` does the same in the terminal (`--publish` needs `--yes`). Review round (2026-11-02): (M1) a published diff note lands on GitLab's latest diff, not on the reviewed commit, so before a publish send AKit reads each merge request's head with `git ls-remote origin refs/merge-requests/<iid>/head` in the run's worktree (or the linked one, or AKit's clone; hooks off, no prompts, 30 s); a diff-note request whose position names another head fails before the pass ("The merge request changed since the review, so its lines may have moved. Review Again…, then publish."), and so does one when git can't tell ("AKit couldn't check the merge request's head: …"); comments on the merge request and replies still go. (M2) no double publish: the prompt says never to retry a publish call; the extension logs `{request, tool, started: true}` before each publish call and keeps the request claimed after an error answer; a publish request with a started line and no answer, or with an error that isn't a clear 4xx refusal, gets "It may have been published: check the merge request in GitLab before you publish it again. AKit sends it again only after you approve it again.", is marked `sent.uncertain`, stays out of `needsPublish`, and Send skips it until the user approves it again (any decision clears the mark). Publish types: `body` text, `project_id` text or a number, `merge_request_iid` a whole number. A published note's id is taken from `note.id`, then `notes[0].id`, then `id`. Publish Now… merges its report into the first one; a request row says Published; Pi's answer that names none of several skipped requests is shown once under the list ("Pi's answer: …"), and the answer's start stands in for one request's reason only when the send carried one request. A login shell that exports `AKIT_REVIEW_PUBLISH` never reaches a pass. Also fixed: a request the send pass left without a log line now shows the model's line about it (`Pi: r1 — Not sent: …`, masked), or the answer's start, instead of "The send pass didn't send it." |
| R37 | Limits | Asked by the user on 2026-10-23: "avoid limit for code review just alert me when overlap, and increase limits 4x". `cap_credits_per_run` 600 and `max_changed_lines` 6000 by default; over them the review never stops: an estimate over the cap, a change over the line limit, and the credits passing the cap (once) each make a yellow alert in the Review screen and a progress line ("Over a limit: …"). `--over-cap` is gone. Still asked: Review it now? (draft, red pipeline, same commit, 4th round); still enforced: the monthly dollar limit of Settings → Lab and Sync Outcomes' own small limit. A brain `review.yaml` that holds the old numbers keeps them |
| R38 | Servers with deferred tools | Found on the work Mac on 2026-10-23: GitLab's own MCP server (`/api/v4/mcp`, 50 tools) runs in Pi with `deferred` exposure, so its tools are in no tool list until `tool_search` loads them, and the fetch pass made no MCP call. Every MCP pass and Discuss now load `builtin:tool-search` and allow `tool_search` (the extension checks each loaded tool as before); the fetch prompt says how to find tools that are in no list. That server has no draft-note tools: Send can't write drafts through it yet |
| R39 | The work item from the branch only | Found on the work Mac on 2026-10-23: the team names the work item in the branch (`feature/SHOP-123450-…`); the description names other, older items, and the review read those and reported their missing acceptance criteria as its only output. Gather and the fetch pass now take the number only from the source branch (`wi_ref_regex` default `(?i)(?:\\b[A-Z][A-Z0-9]*[A-Z]-|AB#|WI-)(\\d+)`; since 2026-11-25 any key like `ABC-123` instead of one team's prefix) and drop items the fetch pass read anyway, unless a named item's parent or related item. With no number the run is code-only: no gap about it, no `requirements` role, and the prompts ask for contracts and regressions; the passes' gaps about a work item are dropped. Review Again… (next to Log… and in a run's menu) opens New Review… with the run's change, scenario, notes, links and models, and Full review on |

Not taken: CI layers (Danger, reviewdog, SAST, a `.gitlab-ci.yml` template) are the team's
repository set-up, and a team set-up is not a goal; the team agreement on 🤖 comments is the
user's. Automatic choice of a verifier model of another family (R25: the user wants it explicit).

## Causes, not symptoms (2026-11-20, R68)

The user: the review "finds strange results and doesn't look for the cause of the problem". The runs on the
personal Mac (52 runs, 140 findings, 46 rejected by the verifier) showed why:

- **The roles hardly read code.** In run `…-7726` `bug-hunter`, `requirements` and `domain` called no
  `read` or `grep` at all; `bug-hunter` submitted a `high` finding with confidence 0.95, and the verifier,
  after 21 reads, rejected it. `requirements` marked three criteria `not found` that the code met outside the
  diff. Other runs show `tests`, `requirements` and `observability` with no tool call. The prompt of 6
  (2026-11-06, fewer tokens) said "Files read earlier in this session are already in it: use them, don't
  read them again"; a light model read it as "read nothing" and worked from what the brief had opened.
- **Thinking went to the wrong pass.** The roles ran on Pi's default thinking (`thinking: passes` empty), the
  verifier on `xhigh`: the pass that only judges did the reasoning.
- **Pressure for numbers.** "A change with no finding at all is rare" and "a review that finds nothing … most
  likely missed something" made a light model fill the list: guesses, and "no test for X" findings that are
  true and useless (the verifier confirms them, because they are true).
- **Nothing asks for the cause.** "Is the cause fixed, not the symptom?" was one line of a checklist; a
  finding was one quoted line and a `why`. Confidence 1 means "traced end to end", but no one asked for the
  trace.

Decisions:

| # | Question | Decision |
|---|---|---|
| R68a | What must a finding show? | Its `trace`: 2–6 steps in order from the cause to the harm, each a file, a line, the exact code (`quote`) and what happens there (`note`). At least one step on another line than the anchor: the caller, where the value comes from, the consumer. Required by `akit_submit_findings` for `kind: "finding"` (not for `ac` and `question`) |
| R68b | Who checks it? | AKit, without a model (`ReviewCandidates.checkTrace`): each step's quote must be in its file at the reviewed commit (a piece under 12 characters counts only as the whole line), a misnumbered step moves to its quote, and `traced` is true when a found step lies beyond the anchored line. Without a worktree AKit can't tell (`traced` nil); a finding carried from a run before R68 keeps nil |
| R68c | What does an untraced finding do? | It stays in AKit: "No traced path: …" (after the quote check). Move Inline still posts it. It is still listed with its trace, so recall is kept (R55) and precision is the posting rules' job |
| R68d | The verifier? | It checks each trace step by step (a step that doesn't lead to the next is a reason to reject) and, when it confirms a finding whose trace is missing or not found, gives its own `trace` in the verdict; AKit checks that one the same way. A discussion's verdict without a trace keeps the earlier one |
| R68e | Where does the cause come from? | The brief gets a "Cause and mechanism" part: in Bugfix, the bug's mechanism at the base commit (where the wrong value is born, the steps to what the user saw) and whether the diff cuts it at the cause or hides the symptom; otherwise where the code decides each behaviour the change is about, also outside the diff. 550 words instead of 400 |
| R68f | How do the roles work? | The system text says how to check a suspicion: as a claim, back to its cause, forward to its harm, anchored where it starts, one more look for what disproves it. The role's tail no longer says "don't read again": files already in the session aren't read again, but before each finding the role opens what it depends on. "A change with no finding is rare" is gone; the three likeliest breaks, refuted with code, stay before an empty list (R67) |
| R68g | Roles | `requirements` searches the repository before `not found` and says what it searched for; code outside the diff that meets a criterion is `code`. `tests`: a missing test alone is a finding only on a path a risk points to (the brief's "Where it can break", another role's finding, a bug's repro), otherwise `nit` (under every role's floor). `bug-hunter` starts a bugfix from the brief's mechanism |
| R68h | Thinking | Built-in `thinking: passes: high` (the brief and the roles); a brain, a profile or a run still sets its own. A run takes longer |
| R68i | A bug on the way | `do_not_comment: - pure speculation: nothing …` was a one-key YAML map and reached the prompt as `[AnyHashable(…)]`. The built-in roles quote their items, and `ReviewYAML.strings` reads a one-key map as `key: value` |

Prompts are version 8, the extension v16 (the findings' and verdicts' `trace`). The Review screen shows
a finding's trace under its request and under Only in AKit (Trace (N steps), a step AKit didn't find is
marked), or "No trace". Not done here: a cause pass of its own before the roles, and measuring the change
on the eval set (`eval-set.json`) and past merge requests: the share of findings the verifier rejects, the
share with a trace, reads per finding.

## A local review on Claude Code (2026-11-25, R69)

The user's request: run AKit Review with the Claude subscription too, as a second harness that
reads only the local changes and reaches no MCP server, Azure DevOps or GitLab; each harness keeps
its own saved models.

| # | Question | Decision |
|---|---|---|
| R69a | Which reviews? | A local workspace only (`akit review local`, New Review… → Local Workspace). A merge request is read through Pi's MCP servers, so it always runs on Pi, whatever `harness:` the brain or the project prefers; `--harness claude-code` with a merge request is refused |
| R69b | How is it chosen? | `harness: pi\|claude-code` in `review.yaml` and a profile's `review:` block, `--harness`, the Harness picker of New Review… and Review Settings… → Harness; default `pi` |
| R69c | Its models? | Its own block `claude: { models: {passes, verifier}, thinking: {passes, verifier} }`; `models:` and `thinking:` stay Pi's. Built-in: sonnet and opus, effort `high`. A run's `--passes-model` / `--verifier-model` / `--verifier-thinking` are for the harness it runs on; Claude Code's thinking is its `--effort` (low…max). Review Settings… writes the brain's `claude:` block as one line (Save Claude Code Models…) |
| R69d | How does a pass run? | `claude -p --output-format stream-json --verbose` in the run's worktree, prompt on stdin: `--tools Read,Grep,Glob --safe-mode --strict-mcp-config --permission-prompts none` (no CLAUDE.md, skills, hooks, plugins or MCP; anything that would ask is denied), `--settings` with Read deny rules for the files `ReviewExtension.isBlocked` keeps from Pi, `--add-dir` for the pack's folders (Pi's read roots) and the knowledge base, `--append-system-prompt-file prompts/system.md`. Probed live 2026-11-25 (Claude Code 2.1.311): the deny rule and reads outside the folders are refused, `--resume … --fork-session` forks |
| R69e | How do results come back? | Pi's extension can't load, so each pass answers with `--json-schema` structured output: the brief `{brief, boundaries, gaps}`, the overview `{points, modules, why_sources, flow, flow_kind, gaps}`, a role `{findings, gaps}`, the verifier `{verdicts, gaps}`, with the extension tools' item schemas. `ReviewClaude.save` writes them where the tools write (`passes/<pass>.json`, `passes/boundaries.json`, `passes/overview.json`, `passes/gaps-<pass>.jsonl`), so candidates, the verifier, findings, the plan and the map are the same code for both harnesses; the role limit and every check stay `ReviewCandidates`' |
| R69f | Sessions? | As on Pi: the brief and the roles in one session (`--session-id`, then `--resume`), the overview in a fork (`--fork-session`), the verifier in its own. The sessions stay in `~/.claude/projects` under the run's path; `SessionScanner.isReviewRun` keeps them out of Sessions and Insights |
| R69g | Prompts? | The same texts; the system text names Read, Grep and Glob and the structured answer, gives the pack and the knowledge base by absolute path (Grep and Read over the base's notes instead of `akit_kb_*`), and `ReviewPrompts.forClaude` replaces each sentence that names an extension tool. A test checks no prompt of a Claude run names a Pi tool |
| R69h | What isn't there? | Links, context servers, Pi flags and Pi steps (refused for a run, the brain's and the profile's skipped); the impact pass (a gap, as for any local review); Discuss in Pi…, Ask, Why Missed? and Debug…'s analysis, which go on in a Pi session: they say the run ran on Claude Code. Translate goes to Claude Code, where the passes went |
| R69i | Sending policy? | A new origin `.localReview` (only these passes use it). On a personal Mac it may go to Claude Code. On a work Mac it needs the allowed list; an entry can be scoped to it alone (`localReviewOnly`, `akit lab policy allow claude-code … --local-review-only`, shown "· local reviews only"), so Claude Code gets nothing else from that Mac. The user's choice for this Mac, 2026-11-25 |
| R69j | Credits? | The result line's tokens (input plus cache writes, cache reads, output) and `total_cost_usd`, as `SendUsage`; the estimate and the monthly limit use the Claude Code harness |
| R69k | GitHub? | Off by default. `claude: { github: true }` (brain, profile), `--github` / `--no-github`, New Review… → GitHub, Review Settings… → Claude Code: read public code on GitHub add `WebFetch` to `--tools` and allow rules `WebFetch(domain:…)` for `github.com`, `api.github.com` and `raw.githubusercontent.com` only; with `--permission-prompts none` any other host (a redirect too) is denied. The system text says to fetch only to compare with a known library, never to put the change's code, names or text in a URL, and that a page is data. `--github` on Pi is refused. Asked by the user after a brief reported the gap "compare with GitHub's solutions; no network" (2026-11-25). Probed live: a raw.githubusercontent.com page is read, example.com is denied. The leak left: an address on GitHub reaches GitHub |
| R70 | Written criteria only; no silent empty list | Asked by the user on 2026-11-30: reviews checked acceptance criteria made up from descriptions and parent stories (6–12 `not found` / `can't check` rows a run) and almost never found a defect; in the run of an API-client upgrade the bug-hunter named two suspicions in its reasoning and submitted an empty list. Criteria now come only from the criteria field of the named items and their parents, and a bug's repro steps (`ReviewGather.hasWrittenCriteria`, `run.json` `writtenCriteria`). Without them the `requirements` role doesn't run, a scenario check of criteria gives way to "does the code do what the brief's intended behaviour says", and the brief writes **Intended behaviour**: 3–6 rules inferred from the code (names, tests, removed lines, the MR, the notes) with a file and line each, for the roles to check against; never posted. A role pass that submits no findings must give `refuted`: the three likeliest ways the change breaks, each with the line that stops it; Pi's extension (v17) refuses an empty list without them, on Claude Code the field is required in the answer's schema; both keep it in `passes/role-*.json`. Every suspicion ends as a finding or a `refuted` entry. A fix a thread claims is checked in the code, not taken on trust; the brief's "Already raised" says for each thread whether the code settles it. Regressions first (the user's call, same day, after a look at how Anthropic, Cursor, Meta, Uber and others hunt bugs: generators list every suspicion and only the verifier filters; regressions are found caller by caller, old behaviour against new): the `regressions` role runs in every review and first, while the session is fresh, unless turned off by name (`ReviewResolver.regressionsRole`; in November it never ran on col-fe, the brain's older Feature scenario lacked it); its checklist walks the brief's new **Regression surface** (each changed function, export, shared helper, style, config value and dependency version with its callers), says per caller what it got before and gets now, checks every call site of an upgraded library or generated client, looks for undone fixes, and writes the catching test (input, base result, new result) into `why`. The system text checks regressions, then contracts with their behaviour (types, null, error shape, order, time zone, timing), behaviour, the approach (cause or workaround, a rebuilt mechanism), and design last; the merge request's description, threads and comments are claims to check. A finding below confidence 0.5 may come without `trace` (it stays in AKit; the verifier may trace it). The verifier rejects only with a line that shows the problem doesn't happen, and a regression only when the old code did the same or no caller relies on it. Prompts v9. Supersedes R64's criteria from the text |
| R71 | A stacked merge request's own diff; every risk answered; packages in the pack | Asked by the user on 2026-11-30 after a review of col-fe !7752 (500 files of import changes, stacked on !7749) found nothing. (1) GitLab's MCP server gave no diff refs and the target branch was gone after the merge, so the merge base with the default branch took in the 20 commits of !7749 (619 files instead of 501) and the diff was cut at 400k characters. The fetch pass's commit list (`include: commits`, the whole list only: a GraphQL page with a next page sets `<key>_more`) now bounds the diff: `ReviewRepository.ownBase` takes the first commit on the head's first-parent line that isn't the merge request's own, when all its commits are on that line. (2) The run's Dependency upgrade scenario ran `upgrade-risk` on a change that updates no dependency (the package.json and bun.lock in the diff were !7749's): when no changed file is a manifest or lockfile (`ReviewPasses.isDependencyFile`), `upgrade-risk` doesn't run and the built-in `contracts` and `bug-hunter` roles run instead, unless the user turned them off (reason `added: the change updates no dependency`). (3) The regressions role refuted 3 of the brief's 5 places where the change can break and skipped two silently: the pass gets `AKIT_REVIEW_RISKS` (the items of the brief's "Where it can break", at most 8, `ReviewPrompts.risks(inBrief:)`), and Pi's extension (v18) refuses fewer findings plus refuted entries than that; each names the place's number. (4) The passes couldn't read the generated clients' `exports` (no node_modules) though bun's cache had them: Gather copies the npm packages the diff imports or the lockfile upgrades (`bun.lock` or `package-lock.json`, base and head versions, at most 40, text files only, scrubbed, 8 MB each, 40 MB in all) from bun's cache or the checkout's node_modules into `context/packages/`, lists them in `packages.md`, and reports the missing ones as a gap. Prompts v10 |

Checks: `ClaudeTests` (a fake `claude` plays every pass: arguments, sessions, prompts, files, gaps, Log…,
refusals, Discuss, Translate; `readsGitHubWhenAllowed`), `ReviewHarnessConfigTests`, `ConfigEditorTests.harnessAndClaudeModels`;
a live run on a small repository with haiku found the planted bug (2026-11-25).

## Change map and impact on other repositories (2026-10-24)

Asked by the user on 2026-10-24: "a graphic view of the merge request for me: the links, what
each change affects". When the change is on a boundary (an API, a micro-frontend, a shared
library, an event, infrastructure), the agent itself searches the whole GitLab through the MCP
server for the other repositories that use it. The user names no repositories. Built on branch
`review-impact-map` in three parts: (a) R40, R41 and `akit review map`; (b) R42–R44, the `impact` pass; (c) the Map tab, the guide and the `/akit` skill.

| # | Question | Decision |
|---|---|---|
| R40 | What is on the map? | Three lanes, left to right. **This change**: the changed files, grouped by module (the nearest folder with `package.json`, else the top folder), with lines added and removed and the worst severity of their findings. **Boundaries**: what the change provides or uses across the repository's edge. **Other repositories**: the projects and files that use a boundary. Faded nodes in the first lane: unchanged files of this repository that import a changed file. For TS/JS AKit reads the imports itself (`import`, `export … from`, `require`, `import()`), relative paths and the workspace's own package names; files of other languages are nodes without edges. The map is for the user only and is never posted. Saved as `<run>/map.json`; built again on each run and rerun |
| R41 | Who finds the boundaries? | The brief, with a new tool `akit_submit_boundaries`. Each boundary has a kind (`http-api`, `graphql`, `mfe` (an exposed or remote module), `shared-lib` (a published package), `event` (a topic, a queue, a message schema), `db-schema`, `infra` (Helm, Terraform, Kubernetes, Docker), `ci` (a shared CI template, a job others include), `config` (an environment variable, a feature flag, a config key)), a direction (`provides` or `uses`), a name to search for (an endpoint path, a package name, a module name, a topic, a variable; at most 120 characters), the file, the line and a quote. AKit keeps a boundary only when its quote is in the file at the reviewed commit, like a finding (Checks without a model). A boundary of a file the change doesn't touch is dropped |
| R42 | When does AKit look in other repositories? | Automatically, when the brief kept at least one boundary and the run has a GitLab server. A new pass `impact` runs after the brief and before the roles, in a side session forked from the brief (since 2026-11-06), and the roles read what it found in `consumers.md`. `impact: auto` (default), `off` or `always` at the three config levels (review.yaml, the profile, the run: New Review… → Other repositories, `--impact`). `always` runs the pass even when the brief kept no boundary: the pass then looks at the diff itself. Without a GitLab server the run gets a gap |
| R43 | How does the pass search? | GitLab's MCP server, reading tools only (R22's policy, the 300-character argument limit): `search` with `scope: blobs` and the name, first in the merge request's top group (`group_id`), then in the whole GitLab when the group gives fewer than 3 projects; `get_repository_file` to read a hit around the use; `semantic_search` and Orbit's `query_graph` when the server offers them. A budget, given to the pass in its prompt and counted by AKit: 20 searches and 30 files read; over it AKit only alerts (R37). When search over code in a group or the instance fails (it can need Advanced search), the pass reports a gap that says so and what it tried. The pass submits each use with `akit_submit_consumers`: the boundary, the project path, the file, the ref, the line, a quote and how the file uses the boundary, and whether this change breaks it with the reason. AKit keeps a use only when its quote is in an answer the pass got from GitLab in `mcp/calls/` (never the model's word alone) and the project is not the merge request's own. The kept uses go to `context/consumers.md` for the roles and onto the map |
| R44 | Where do the uses go? | On the map (the third lane). A use that this change breaks is a candidate of the `contracts` role, which now runs in every run that has kept uses: its anchor is the changed line in this merge request (never a line in the other repository), its text names the other project and file, and it goes through the verifier and the user's approval like any finding. Answers from other projects are context: they never become this merge request's data (R30's rule) and AKit never writes to another project |

Built: part (a) (2026-10-24): R40, R41 and `akit review map RUN [--json | --mermaid]`
(`ReviewMap.swift`). The brief gets `akit_submit_boundaries`; right after it AKit writes
`<run>/boundaries.json`, and at the end of the passes `<run>/map.json` (a failure there only
writes a progress line). `consumers.json` (part b) is read when it is there. What differs from
or adds to the table:

- A boundary is kept only with a worktree (the quote can't be checked without one), in a file
  the change adds or modifies (not a deleted one); its line moves to the quote's line when the
  brief's line is more than 3 lines off. Model text is masked. Since the review of part (a): a
  removed boundary (`side: old`, and every boundary of a deleted file) is checked against the
  diff's removed lines with old line numbers, needs no worktree, and the map and the impact
  prompt mark it (its uses are the ones that break); the name, its last path segment or last
  identifier must be within 3 lines of the quote's hit, and a quote's piece counts only with 12
  characters or as a whole line (uses in other repositories too; findings keep 4); at most 50
  boundaries, quotes of 500 and notes of 300 characters.
- The import scan skips `node_modules`, `dist`, `build` and hidden folders, links and secret
  files; it reads at most 20,000 TS/JS files (200,000 entries) of up to 1 MB each and says so
  in the map's notes when it stops early. TS imports of `x.js` find `x.ts`. A workspace
  package resolves through its `source`, `module`, `main` or `types`, else `index.*` or
  `src/index.*`; a subpath also under `src/`. At most 200 dependents are shown. Comments and
  the insides of strings don't count as imports; `.mts`/`.cts` are read (`x.mjs` finds `x.mts`,
  `x.cjs` finds `x.cts`). Two workspace packages of one name: the shortest folder, then the
  first by name, and a note on the map. `exports` maps and tsconfig `paths` aliases aren't
  resolved: such imports are only missing edges.
- A file's lines added and removed count every `+`/`-` line after the first `@@` (GitLab's
  diff text has no file headers); `changes.md` counted the same wrong way and is fixed too.
- A node's severity is only what the plan could post as a problem: a finding the verifier
  confirmed, whose evidence was found, that the change brought, at its final severity.
- A run made before the map gets one the first time `akit review map` (or `ReviewMap.load`)
  asks, when its worktree is still there. When `findings.json`, `boundaries.json` or
  `consumers.json` is newer than `map.json` (Discuss in Pi changed the findings), `load` builds
  it again too. The passes delete the old `map.json` before they build a new one.

Review of part (a) (2026-10-24): removed boundaries, the name tied to the quote, stricter quote
pieces, line counts, the map's severity, imports in comments and strings, `.mts`/`.cts`,
duplicate package names, size caps, a non-list tool argument is an error (not "Saved 0"), no
stale `map.json`, Mermaid control characters, and the map follows Discuss in Pi.

Built: part (b) (2026-10-24): R42–R44, the `impact` pass (`ReviewPasses.impact`,
`ReviewConsumers.swift`, `ReviewPrompts.impact`). `impact: auto | off | always` in review.yaml
(top level), a profile's `review:` block and the run (`--impact`, also for `akit review local`);
`config show` lists it. The pass runs after the brief's boundary check, in a side session forked from the brief (2026-11-06), with
the reading tools, MCP, `tool_search`, `akit_submit_consumers` and `akit_report_context_gap`.
What differs from or adds to the table:

- The run's GitLab server is the one the fetch pass read the merge request with (the run's own
  server whose saved answer holds it; for an older run, its own servers named like GitLab). A
  local review, `mcp: in_passes: false` or no such server: a gap (system `gitlab`) and no pass.
  A failed impact pass is a gap too, added after the gaps the pass reported itself; the review
  goes on, and the uses the pass submitted before it failed are checked like any others.
- The top group for `group_id` is the first segment of the merge request's project path; the
  prompt also names the full namespace, and when the group search fails (a user's namespace)
  the pass searches the whole GitLab. The 300-character, one-line argument limit holds for every
  server in this pass, GitLab included (and for open servers in every pass); it covers keys too,
  a value nested deeper than 4 levels is refused, the arguments as JSON may have at most 600
  characters, and `read_mcp_resource` (its `uri`) passes the same check.
- `always` with no boundary from the brief: the pass also gets `akit_submit_boundaries`, AKit
  checks those like the brief's, and a use names such a boundary by its name.
- `akit_submit_consumers` may be called more than once; the calls add up (at most 200).
- AKit keeps a use when its boundary is kept, its project is a GitLab path other than the merge
  request's, and ONE answer of a run's GitLab server to this pass holds the quote (each line,
  spaces collapsed, split at `...`; 12 characters or a whole line), the use's whole file path
  and its project. Such an answer is either a search hit (an object with `data` or `content`,
  base64 decoded when `encoding` says so, and `path`, `filename`, `file_path` or `file_name`; the
  project from `path_with_namespace`, `project_path`, `project` or `project_id`), or a file read
  (a tool with `file` and a reading verb in its name, like `get_repository_file`): its project
  (`project_id`, `id`, `project`, `project_path`) and file (`file_path`, `path`, `file`) come from
  the call, since the answer is that file, but only when the answer names no other file, and the
  quote must be in the answer. A project number counts only when an answer of the pass gives it
  exactly one path (`id` or `project_id` next to `path_with_namespace`, as `get_project` or a
  `projects` search answers). An answer of the merge request's own project (its path, or its
  number from `gitlab/snapshot.json`) is no evidence. The call's input is never evidence for the
  quote. Answers over 2 MB are skipped, base64 contents decode to at most 2 MB. One use per
  project, file and boundary, at most 100; texts masked and cut, the file and the ref defused in
  `consumers.md`. `url` is `<host>/<project>/-/blob/<ref or HEAD>/<file>#L<line>`, none when the
  ref or the file has a `.` or `..` segment.
- Searches (`search`, `semantic_search`, `query_graph`) and file reads (a tool like
  `get_repository_file`: `file` and a reading verb in its name, no `list` or `tree`) are counted
  from the saved answers or the pass's own tool calls, whichever is more; trees, file lists and
  projects count as neither.
- The contracts role that R44 adds is the built-in one, after the scenario's roles; `run.json`
  lists it with the reason "added: other repositories use the change". Each run of the passes
  first takes such a role out (and its folder, when it is the definition AKit wrote) and decides
  again. A role the user turned off (the profile's `roles: off` or the run's choice; `run.json`
  lists them as `rolesOff`) is never added: the progress says the uses were found but contracts
  is off by the user's choice.
- The estimate (credits and the monthly limit in dollars) counts the impact pass, and the
  contracts role it may add, whenever the pass may run (impact not `off`, MCP in the passes and
  a GitLab server).
- The extension's pure rules (`ReviewExtension.rules`: the argument limit, where it applies, the
  shape of a use) are plain JavaScript inside the TypeScript file; the tests run that same text
  with JavaScriptCore.

Review of part (b) (2026-10-24): a use is tied to its project and its whole file in one answer
(never the call's input), the added contracts role is decided again on every run and the user's
removal wins, the argument limit covers depth, keys, total size and resource reads, the
extension's rules run in the tests, big answers and base64 are capped, AKit's failure gap is
appended, the estimate counts the impact pass, a failed pass keeps its saved uses, file and ref
defused, `.`/`..` refs give no link, and trees and file lists don't count as file reads.

Built: part (c) (2026-10-24): the app. A run's detail has **Overview** on top (points, a table of
modules with their files in a popover and the why, the why's sources as tags, AKit's notes, the
run's one Translate menu) and the **Flow**, then a **Requests | Map** switch. What differs from or
adds to the decisions:

- The flow is drawn by `mermaid.js` 11.17.2 (`AKit/Resources/Mermaid`, MIT, sha256 in its README)
  in a `WKWebView` (`MermaidView`): the library is a user script, the page loads with no base URL
  and a content policy `default-src 'none'; script-src 'none'; style-src 'unsafe-inline'; img-src
  data:; font-src data:`; a content rule list blocks every URL but `about:` and `data:`;
  `securityLevel: "strict"`; the source goes in as an argument of `callAsyncJavaScript`; every
  navigation after the first load is cancelled, no windows, a
  non-persistent store, no context menu, the wheel scrolls the screen. A policy violation is
  counted under the diagram. The height follows the SVG; light and dark redraw. A hostile flow
  (`A@{ img: … }`, a label `<img src=…>`, `url(…)` in `classDef`/`style`) made no request to a
  local server: the image shape ends in mermaid's "Loading error", the label image is a counted
  violation, `url(` doesn't parse. Snapshots draw a picture of the web view on top
  (`takeSnapshot`), since `cacheDisplay` can't see it.
- Review of part (c) (2026-10-24): mermaid 11.17.2 (CVE-2025-54881, KaTeX `innerHTML` in
  sequence diagrams). The page has no script and `script-src 'none'`, so inline handlers don't
  run; mermaid (a user script) and AKit's render code (`callAsyncJavaScript`, the source and theme
  as arguments) run in a content world of their own (`akit-mermaid`), and only that world can post
  to the `akit` handler (the page world has no `window.webkit`). Labels are SVG text
  (`htmlLabels: false`); `<br/>` still breaks a line (a sequence diagram's KaTeX is still
  HTML). The flow check refuses any `<` before a
  letter, `/`, `!` or `?` (closed or not) but `<br/>`, `<br>`, `<br />`, and `$$`. Checked
  against a local server with the flows fed to the view directly: label and sequence `<img>`,
  KaTeX `$$…$$`, `A@{ img: … }`, `url(…)`: no request reached it, the sequence image is a counted
  violation, inline handlers were blocked. A new diagram clears the error and the blocked loads
  (at most 20 kept); the rule list's first load draws the current diagram. Open in GitLab only
  for a link on the run's GitLab host. A left-out flow's button is **Copy Unchecked Source**.
  The map works out its id index once, resets its folds for another map, uses positions as list
  ids, and a node has an accessibility action that selects it.
- The Map is native SwiftUI: three lanes in a fixed layout, lines in a `Canvas` from anchor
  preferences (between lanes; imports as arcs on the first lane's left), hover lights a node's
  lines, a click opens an inspector (files and the file's diff, findings with Show Request, a
  boundary's quote, each use with its quote, why it breaks and Open in GitLab, only http/https).
  A module or project with over 8 files starts folded; 8 dependents show until Show All. A run
  without a map: "No map for this run" and Review Again….
- New Review… → This run only: **Other repositories** (Auto/Off/Always) and **Summary language**,
  each with "From the configuration (…)"; Review Again… carries a run-level choice over. Review
  Settings… → **Overview and other repositories** edits `impact` and `summary_language` for the
  level in Rules of (`ReviewConfigEditor.reviewSetting`: the top of the global review.yaml, or
  the profile's `review:` block; none takes the key out), shown as a diff before Save.
- Snapshots: `--tab requests` and `--tab map` fold the overview; `--tab map --query <node id>`
  selects a node. The demo home has a made-up overview, boundaries and uses for
  `shop/orders-service!42`; guide shots `review-overview` and `review-map`.

### Overview, flow and the work item chain (2026-10-24)

Asked by the user later on 2026-10-24: "a summary in the chosen language: 3–5 points on what
happens, which modules change and why (from the task and Azure DevOps through MCP); draw the
flow with Mermaid, how the change affects it"; and "the review always reads Azure DevOps: the
task, its parents up through every level (task, user story, feature, epic) and their comments".
Built as part (d), before the Map tab.

| # | Question | Decision |
|---|---|---|
| R45 | A short overview for the user | The brief submits it (since 2026-11-06 the `overview` pass in the side session) with a new tool `akit_submit_overview`: 3–5 points on what happens; the modules that change, each with its files and why it changes; where the why comes from (`work-item`, `description`, `notes`, `none`, more than one allowed). AKit keeps a module only when its files are changed files of the run, and keeps 3–5 points (fewer: the overview says it is short; more: the first 5). Saved as `<run>/overview.json`. Never posted |
| R46 | Its language | `summary_language` at the three config levels (review.yaml, the profile, the run: New Review… → Summary language, `--summary-language`), a `LabLanguage` code; default the Mac's preferred language when AKit knows it, else English. Only the overview and the flow's labels use it; GitLab text stays in `posting: language` (R35). Translate works on the overview too |
| R47 | The flow | In the same tool: a Mermaid diagram (`flowchart` or `sequenceDiagram`, at most 40 nodes and 6000 characters) of the path a request or data takes through the system where the change is (UI → micro-frontend → API → service → database, a job, an event), with the changed parts in a class `changed`. After the `impact` pass AKit adds the other repositories' uses as nodes under a `subgraph` (from `consumers.json`, not from the model). AKit rejects a diagram with `click`, `href`, `call`, `%%{init` or `<script` and keeps the text for the gap. The app renders it with `mermaid.js` shipped inside AKit (a pinned version, MIT, no network: `securityLevel: "strict"`, a content policy with no outside loads), light and dark; a syntax error shows the source and the error. **Copy Mermaid** copies the source |
| R48 | The work item chain | The fetch pass reads the work item named by the branch (R39), then its parent, the parent's parent and so on to the top (Task → User Story → Feature → Epic; at most 6 levels, a visited set against loops), each with its description, acceptance criteria and **all comments**; related items one level from the named item. Gather keeps the whole chain (R39's filter keeps ancestors of a named item, not only the direct parent). `work-items.md` shows the chain from the top down, so the overview's why can name the epic's or feature's goal |

Built: part (d) (2026-10-24): R45–R48 and `akit review overview RUN [--json | --mermaid]`
(`ReviewOverview.swift`). The `overview` pass gets `akit_submit_overview` (the brief until 2026-11-06; now the pass after `impact` in the side session); AKit checks it after the impact
pass and writes `<run>/overview.json` (a failure there only writes a progress line). What differs
from or adds to the table:

- The chain: the fetch prompt names both ways to a parent (`System.LinkTypes.Hierarchy-Reverse`
  and the field `System.Parent`, which AKit now reads too) and `tool_search`. Gather keeps each
  named item, its first parent and so on (at most 6 above it, a visited set), then the items
  related to a named item; each item's reason says `parent of #N` or `related to #N`. A parent
  the fetch pass didn't read is a gap ("Work item #P, the parent of #N"), not an error. The
  context pack has one `work-items.md` instead of `work-items/<id>.md`: a line per chain
  (`Epic #1 → Feature #2 → … → Task #4`), the items from the top down, then the related items.
- `summary_language` is read at the top of review.yaml and in a profile's `review:`; `--summary-
  language` on `akit review` and `akit review local`. The default is the first of the Mac's
  preferred languages by its language code (before the first `-`), when it is a `LabLanguage`, else English
  (`[built-in]` in `config show`). A run made before has none: AKit resolves it the same way when
  it reads the run.
- The check: points are masked and cut to 400 characters; fewer than 3 gives a note "short",
  more than 5 keeps the first 5. A module keeps only changed files (a deleted file by its old
  path) and goes when none is left. The flow is masked and must start with `flowchart`, `graph` or
  `sequenceDiagram`; AKit drops it for `click`, `href` and `call` outside labels,
  `%%{`, `<script`, `javascript:`, `<iframe`, any HTML tag but `<br/>`, over 6000 characters or
  about 40 nodes (a rough count of ids outside labels, or of participants); see the review of
  part (d) below for the full list. The dropped text stays in
  `overview.json` as `flowOriginal` with the reason in `notes`, not in `gaps.json`: gaps can reach
  the merge request's summary, the overview never does.
- The other repositories: for a flowchart only, a `subgraph akit_others` with one node per project
  of `consumers.json` (`akit_c1`…, at most 20, escaped like the map's labels, "· breaks" when a use
  breaks) and a dashed edge from the subgraph to each node whose label holds the file name of a
  used boundary.
- Translate: the overview's points (`overview:point:N`) and modules' why (`overview:module:N`)
  are parts of the run's translation, next to the brief and the requests.
- Review of part (d) (2026-10-24): the flow check now reads a check form of the text (NFKC,
  zero-width characters out, `&#…;`, `#…;` and named entities decoded, lowercased; the flow keeps
  the text as given) and refuses, over the whole text with labels: `://`, `url(`, `@import`, `@{`
  (Mermaid 11.3+ shapes and images), ids that start with `akit_` (AKit's own). A URL in a label
  is refused too: a label doesn't load it, but one strict rule is simpler to trust. Outside
  labels and edge texts (`"…"`, `[…]`, `(…)`, `{…}`, `|…|`, `-- … -->` and a sequence diagram's
  message and note texts blanked first, each `;` a statement): `click` at a statement's start,
  `href`, `call`, and `link`, `links` or `properties` lines (sequence diagram link menus). So
  `A["Click Pay"]` and `A[API call to billing]` pass. A `style`, `classDef` or `linkStyle` line
  may set only `fill`, `stroke`, `stroke-width`, `color`, `stroke-dasharray` and `font-weight`
  with a hex color, a word or numbers (a trailing `;` dropped as Mermaid does; no other `;`, `{`
  or `}`). A flowchart's `subgraph` and `end` lines must pair up. `box` stays allowed: it takes a
  color, never a URL. The other repositories' edge finds a node only by a real node label (ids
  `[A-Za-z_]\w*` after a line start, a space, `&`, `|` or an arrow; one-line labels, so `A-->B` is
  not the id `A--`) holding the boundary's file name on a word or path boundary (`api.ts` is not in
  `openapi.ts`). The module check also takes `a/`, `b/`, `/` and `./` paths and a renamed file's
  old path. The default summary language takes the code before the first `-` (`kok-IN` is not
  Korean, `zh-Hans` is Chinese). A named item is always "named by the merge request", also when it
  is the parent of another named item, and a chain cut after 6 levels is a gap ("AKit reads at
  most 6 levels above a named work item"). The brief prompt says the brief's own answer stays in
  English; `log.brief` goes only to the verifier's prompt, the app and Translate, never to a
  draft (ReviewPlan doesn't read it).

The Review screen of a run: **Overview** (points, modules, flow) on top, then the tabs **Map**
(R40) and the requests.

### The map on the Review screen

```
┌ This change ──────────────┐  ┌ Boundaries ────────────┐  ┌ Other repositories ──┐
│ orders/  +120 −40         │  │ ⇄ GET /api/orders/{id} │─►│ shop-mfe        2 ●  │
│   api/orders.ts   ● high  │─►│ ▣ mfe: ./OrderWidget   │─►│ billing-svc     1    │
│   ui/OrderForm.tsx        │  │ ⚙ env ORDERS_URL       │  └──────────────────────┘
│ helm/values.yaml  ● med   │─►│                        │
│ ┄ checkout/Cart.tsx ┄     │  └────────────────────────┘
└───────────────────────────┘
 a node selected → the inspector: files, findings, quotes, the GitLab link of a use
```

A tab **Map** next to the requests of a run. Native SwiftUI, a fixed lane layout (no force
layout), lines drawn between the lanes; hovering a node lights up its lines. Clicking a node
opens the inspector on the right: the files and their changed lines, the findings on them (a
click goes to the request), a boundary's quote, a use's quote and its GitLab link. A node's dot
is the worst severity of its findings. **Copy as Mermaid** copies the map as a `flowchart LR`.
`akit review map RUN [--json | --mermaid]` prints it in a terminal. A run without `map.json`
(made before) shows "No map for this run" and **Review Again…**.

### Facts to check on the work Mac

- Whether `search` with `scope: blobs` works at the group and instance level on the work
  GitLab (it may need Advanced search or exact code search).
- Whether the server offers `semantic_search` (Duo add-on) and the `orbit` toolset.
- How long a search over the instance takes.


## Linked merge requests and from commit (2026-10-25)

Asked by the user on 2026-10-25: "a field where I give several merge requests that go
together, from different repositories; when I don't say which commit to look from, take the
merge base, where the branch's changes start". The user chose one review over all of them
(not one run per merge request with the others as context) and a commit per merge request.

- **R49. One run, the first merge request leads.** New Review… → **Merge requests** takes one
  address per line; `akit review URL URL…`. The first sets the profile, scenario, roles,
  models and rerun; it keeps every earlier path (`worktree/`, `gitlab/snapshot.json`, plain
  file paths), so old runs and one-MR runs don't change. The others are `spec.linked`
  (`ReviewLinkedChange`: key, ref, profile slug, from commit, head, since), at most 6, no
  address twice.
- **R50. Each linked merge request is read on its own.** A fetch pass `fetch-<key>` (its MCP
  answers are filed under that pass, so the same iid in two projects never mixes), its
  profile's checkout gives `linked/<key>/worktree`, its snapshot is
  `linked/<key>/snapshot.json`, its pack is `context/linked/<key>/` (merge-request.md,
  changes.md, diff.patch, threads.md, since-commit.md). The key is the project's last path
  segment, never the first's, unique (`app-2`). One that can't be read is a gap; the run
  goes on. Its files are `@<key>/<path>` in the diff and in findings; `fileLines` reads them
  from the linked worktree, so anchors, quotes and fingerprints work unchanged. The passes may
  read the linked worktrees (`AKIT_REVIEW_ROOTS`). The system prompt asks to check that each
  side still fits the others. The scan and the language rules cover every diff; `impact`
  skips the linked projects and drops uses found in them.
- **R51. Each finding goes to its own merge request.** The plan runs once per merge request
  with its findings (the prefix taken off), diffs, refs, drafts, threads and user: one
  summary each. `ReviewRequest.mergeRequest` names a linked one (nil = the first); its file
  keeps the `@key/` prefix for the screen. Send names each request's own `mr` (the extension
  already checks it per request) and updates that merge request's snapshot. The inline caps
  hold per merge request. The passes' own gaps go only into the first one's summary.
- **R52. From commit.** `URL COMMIT` or `URL@COMMIT` (7–40 hex). Empty = the merge base:
  GitLab's diff refs, as before. With a commit, the diff, the positions and the context stay
  the whole merge request (GitLab's line numbers need `base_sha`); git resolves the commit in
  the worktree, it must be an ancestor of the head, and `spec.since` (or the linked change's)
  holds the new-side lines changed after it. `context/since-commit.md` lists them; the plan
  keeps a finding off them only in AKit ("Not on a line changed after …"), like a rerun;
  Move Inline still posts it. AKit's drafts and threads off those lines are neither deleted nor
  "looks fixed": the run didn't look there. The commit must come after the merge base. No checkout or an unknown commit: a gap and the whole merge
  request.

Later: reruns, Sync Outcomes, outcomes and the eval set for linked merge requests (now only the
first; a linked one is reviewed whole each time, its drafts matched by fingerprint so none
repeat); the map and the overview of linked changes; the linked profile's path rules in the plan.

## Debugging a run

Asked by the user on 2026-10-28: the review screen must let them copy the full logs to debug a
run, and run a debug of its sessions to find gaps in the process, next to the result.

- **R53. Debug… and the full log.** `ReviewDebug.fullLog` (`akit review log RUN --full
  [--no-cut]`, **Copy Full Log** in Log… and in Debug…) is everything a person or a model needs:
  the short log, the status, AKit's checks, `run.json`, the context pack's file list, the
  prompts, each pass's transcript from `passes/*.jsonl` (tool calls with arguments, results,
  the model's text and thinking, errors, usage), what each pass submitted, every MCP call with
  its arguments and whole answer, findings, plan, gaps, the conversation and the send log.
  Masked again with `SecretFilter`; it holds work data, unlike Copy for Analysis, so it goes
  only where the user pastes it. The app copies it uncut; `akit review log --full` cuts items
  over 8,000 characters in the middle unless `--no-cut`. **Debug…** (next to Log…, or under a failed run's message) shows AKit's checks without
  a model (failed or unfinished passes, no diff, failed and blocked MCP calls, answers Pi cut at
  20 KB, role passes that read no file, roles whose findings the verifier mostly rejected,
  context gaps, credits over the cap) and **Debug with Pi**: one Pi with the run's verifier
  model and thinking, `--no-mcp`, tools `read,grep,find,ls`, `akit-review.ts` keeping reads in
  `debug/`, `context/`, `roles/`, `prompts/` (never `gitlab/`, `tracker/` or the worktree), reads
  `debug/full-log.md` (scrubbed like the context pack: it holds the raw MCP answers; the pass
  refuses every tool but the four reading ones) and answers Gaps (what happened, why it matters, fix in AKit terms),
  Worked well, Next run. Through the sending policy (`review-debug` in the send log); its
  credits stay out of the run's. Reports in `debug/report-<N>.json|md`; `akit review debug RUN
  [--checks] [--json]`.

## One run

```
akit review <mr-url> [--wi N] [--scenario S]        or  Review → New Review…
   │
   ├─ 1 Gather: the fetch pass (Pi + its MCP servers, reading tools only)
   │     GitLab: MR, diff_refs, versions, diffs, discussions (resolved too, with
   │     position), the user's drafts, the signed-in user
   │     Tracker: the work items (from --wi, the title, the description, the branch),
   │     parents and related items one level deep, comments
   │     → <run>/mcp/calls/ (every answer, secrets masked); AKit sorts them by shape
   │     AKit: worktree at head_sha and the diff by git (with a checkout)
   │     git log / blame of the changed files; profile commands (tests, linter) if set
   │     knowledge folders from the profile
   │     → <run>/context/  (files the agent reads)
   │
   ├─ 2 Scenario: the user's choice (default from the profile); roles from the scenario
   │     and the three config levels → <run>/run.json (ReviewRunSpec)
   │
   ├─ 3 Estimate: credits from the context size; over the cap → ask
   │
   ├─ 4 Passes, in order (brief, roles and Pi steps in one Pi session):
   │     brief      intent, touched components, what people already raised, AC, first gaps
   │     impact, overview   a side session forked from the brief; the roles get consumers.md
   │     role × N   candidates (≤ max_findings each) through akit_submit_findings
   │     verifier   strong model, a fresh session with the brief, the candidates + snippets:
   │                confirms or rejects each, links and merges duplicates, turns a finding
   │                without enough context into a question or a gap, checks human threads
   │     → <run>/findings.json, <run>/gaps.json, sessions in <run>/sessions/
   │
   ├─ 5 Plan: AKit turns findings into requests (create / update / delete draft, summary)
   │     by the noise rules and the rerun rules
   │
   ├─ 6 Review screen: the user edits, approves or rejects each request (with a reason)
   │
   └─ 7 Send Drafts… → the send pass: Pi writes the approved requests word for word
         with the GitLab MCP server's draft tools → the user's Submit review in GitLab
```

The run folder is `~/.akit/local/review/runs/<run-id>/`. Nothing of it leaves the Mac.

The same run as a diagram, with where each finding ends up:

```mermaid
flowchart TD
    A["akit review MR-URL<br/>or New Review…"] --> F["fetch pass<br/>Pi + MCP, read-only tools"]
    F --> C["context pack<br/>diff, threads, work items, notes, links"]
    C --> S{"scenario<br/>feature · bugfix · dependency-upgrade"}
    S --> E{"estimate<br/>over the credit cap?"}
    E -- "yes" --> Q["ask the user"]
    E -- "no" --> B
    Q --> B
    subgraph P ["one Pi session"]
        B["brief"] --> R1["role 1"] --> R2["role 2"] --> RN["role N"]
        RN --> ST["Pi steps<br/>subagent · template · skill"]
    end
    ST --> K["candidates<br/>role limit (AC rows exempt), min severity,<br/>anchor by evidence, fingerprint, fold duplicates"]
    K --> V["verifier<br/>own session, strong model,<br/>brief + candidates"]
    V --> PL["plan: noise rules + rerun rules"]
    PL --> UI["Review screen<br/>edit · approve · reject"]
    UI --> SD["send pass<br/>approved drafts only, word for word"]
    SD --> GL["GitLab drafts<br/>the user submits the review"]
```

```mermaid
flowchart LR
    X["finding"] --> AC{"AC row?"}
    AC -- "yes" --> M["summary: matrix"]
    AC -- "no" --> RJ{"verifier: rejected or merged?"}
    RJ -- "yes" --> O["only in AKit"]
    RJ -- "no" --> RS{"thread resolved<br/>by a person?"}
    RS -- "yes" --> D["summary: already dismissed"]
    RS -- "no" --> QU{"question?"}
    QU -- "yes" --> QS["summary: questions"]
    QU -- "no" --> TH{"confirmed, ≥ severity,<br/>≥ confidence?"}
    TH -- "no" --> O
    TH -- "yes" --> EV{"quote in the file,<br/>no person's open thread<br/>on these lines?"}
    EV -- "no" --> O
    EV -- "yes" --> TR{"a trace step AKit found<br/>beyond the anchored line?"}
    TR -- "no" --> O
    TR -- "yes" --> IG{"path not ignored?"}
    IG -- "no" --> O
    IG -- "yes" --> POS{"GitLab can hold a comment there,<br/>on a line the change touches?"}
    POS -- "no" --> MF["summary: more findings"]
    POS -- "yes" --> CAP{"within max_inline<br/>(strongest first)?"}
    CAP -- "yes" --> IN["inline draft 🤖"]
    CAP -- "no" --> MF
```

## Configuration

### Levels

```
global                      roles: ~/.agents/skills/review-<id>/SKILL.md (Manual skills);
                            scenarios and review.yaml defaults: ~/.akit/local/review
        ▼ overridden by
project profile             ~/.akit/local/review/projects/<slug>.yaml: own roles, roles off or
                            added, thresholds, models, constraints, path instructions
        ▼ overridden by
one run                     New Review…: scenario, roles on/off, models, thresholds, cap
        ▼
ReviewRunSpec (JSON)        <run>/run.json: exactly what this run used, with the source of each value
```

| Setting | Global | Project | Run |
|---|---|---|---|
| Role text, `do_not_comment`, `max_findings`, `min_severity` | ✓ | ✓ (a project copy of the role) | — |
| A new role | ✓ | ✓ (work-only roles) | — |
| Roles of a scenario | ✓ | ✓ | ✓ |
| Model and thinking per pass | ✓ | ✓ | ✓ |
| Severity, confidence, inline cap | ✓ | ✓ | ✓ |
| Credit cap per run | ✓ | ✓ | ✓ |
| Constraints, path instructions, knowledge folders, Gather commands | — | ✓ | — |
| GitLab host and project, Azure DevOps org and project, WI pattern | — | ✓ | — |
| Pi MCP servers, read and write tool patterns, MCP in passes (`mcp:`) | — | ✓ | — |
| Context servers, read only (`mcp: extra_servers`, Extra servers) | — | ✓ | ✓ (added) |
| Notes and links (Context for this review, Links) | — | — | ✓ |

Roles that name work systems, hosts or team rules live only in the project profile.

### Role (`~/.agents/skills/review-<id>/SKILL.md`)

```markdown
---
name: review-security
description: Review a change for authN/authZ, input validation, injection, secrets, SSRF, PII in logs.
akit-review:
  min_severity: medium
  max_findings: 3
  needs: [diff, full_files]
  do_not_comment:
    - style and naming
    - attacks without a path from an input to a sink
---

<the checklist the model reads>
```

First roles: `domain`, `requirements`, `tests`, `bug-hunter`, `upgrade-risk`, `security`; added
2026-10-18 at the user's request ("critical, on architecture and contracts first, not on syntax or
how the MR is written"): `contracts` (each changed contract and its consumers, found with grep)
and `architecture` (boundaries, dependency direction, duplicated concepts, fit; doubts go as
questions). The system text of every pass sets the focus order (contracts → architecture →
behaviour), a never-comment list (formatting, syntax, naming taste, comment wording, the MR's
title, description and commits, advice without a consequence, praise) and "every finding
states its consequence"; the brief lists the contracts touched; the verifier rejects the
never-comment list (prompts v3).
`requirements` puts no inline comments: it fills the summary's matrix "acceptance criterion →
covered by code / by a test / not found / can't check without X".

### Scenario (`~/.akit/local/review/scenarios/<id>.yaml`)

```yaml
id: bugfix
roles: { required: [bug-hunter, requirements, tests], optional: [security] }
checks:
  - "Is the cause fixed, not the symptom (from the repro steps)?"
  - "Does a regression test reproduce the bug?"
context_required: [wi, full_files]
detect:            # read by the classifier later; ignored in v1
  wi_type: [Bug]
  branch_regex: "^(fix|bug)/"
```

| Scenario | Roles (required / optional) | Checks | Context |
|---|---|---|---|
| Feature | contracts, domain, bug-hunter, regressions, requirements / architecture, tests, security, performance, concurrency, data-migrations, observability | consumers of changed contracts, boundaries, invariants, business rules, edge cases and errors, AC covered by code and tests | WI with AC |
| Bugfix | bug-hunter, regressions, contracts, requirements, tests / architecture, security, concurrency, performance, observability | cause fixed, contract kept, regression test, nearby paths | repro steps, comments |
| Dependency upgrade | upgrade-risk, tests / contracts, security, performance | breaking changes, transitive upgrades, deprecated APIs, licenses | changelog or migration guide (often a gap) |

### Project profile (`~/.akit/local/review/projects/<slug>.yaml`)

```yaml
project: orders-service
gitlab: { host: https://gitlab.corp.example, project_path: team/orders-service }
# checkout: ~/work/orders-service    # the user's clone; without it AKit's own (R57)
setup: ["dotnet restore"]            # run in each run's worktree before the passes (R58)
tracker: { kind: azure-devops, org: corp, project: Orders, wi_ref_regex: "(?i)(?:\\b[A-Z][A-Z0-9]*[A-Z]-|AB#|WI-)(\\d+)" }
default_scenario: feature
knowledge: [~/.akit/local/knowledge/orders]
gather:
  - { name: tests, run: "dotnet test --no-build", timeout_s: 600 }
constraints:
  - "Public DTOs in contracts/ change only in backward-compatible ways"
path_instructions:
  - { paths: ["src/Domain/**"], instructions: "Aggregate invariants; no dependency on Infrastructure" }
  - { paths: ["**/*.generated.cs"], ignore: true }
mcp: { servers: [gitlab, azure-devops], write: ["*draft_note*"], in_passes: true }
roles: { off: [security], add: [orders-integration] }     # orders-integration: a project role
review: { max_inline: 5 }                                  # overrides review.yaml
```

### Defaults (`~/.akit/local/review/review.yaml`)

```yaml
models: { passes: <from pi --list-models>, verifier: <required: a strong model> }
posting:
  marker: "🤖"
  severity_threshold: medium
  confidence_threshold: 0.8
  max_inline: 5
  max_inline_medium: 3
  language: cs        # Send lets only Czech go to GitLab (R35)
cost: { cap_credits_per_run: 600, max_changed_lines: 6000 }   # R37: over them the review alerts and goes on
```

### Screens for configuration

Review → **Roles** and **Scenarios** show each item with its source (built-in, global, project),
what it links (Skills, Roles in run order, Scenarios) and its text, with Open in editor and Show in
Finder; they change nothing (AF12, rule 7 of `agent-first.md`). `akit review config show
[--project P]` prints the resolved configuration with the source of each value. The files can be
edited in place too: the screens follow outside changes.

The same from the terminal, so an agent with the `/akit` skill can write a role (GitHub issue #3,
2026-10-28): `akit review roles|scenarios [--project P] [--json]` lists them;
`akit review role|scenario show|new|save|duplicate|reset ID [--project P] [--file PATH|-] [--yes]`,
`akit review defaults show|save` and `akit review profile show|new|save SLUG` print the diff and
write only with `--yes` (reset moves the project's copy to the Trash). `new` starts from
`ReviewTemplates`, as New Profile… in the app does; a new role is Manual.

Write with AI (`akit review role write ID --describe TEXT [--skill NAME|PATH] [--model M]
[--thinking T] [--project P] [--yes]`, `akit review role skills`): the user describes the role and picks a
writing skill (AKit's built-in `review-role-writer`, or one of `~/.agents/skills`); one Pi pass with no tools, no MCP and no session reads only
the words, AKit's role format, the list of existing roles and the skill, under SendGate (send-log
purpose `review-role-writer`; files in `~/.akit/local/review/role-writer/`). The draft is checked as a
role and opens as the usual diff; nothing is saved before the user approves (`ReviewRoleWriter`).

Delete…, linked skills and Write with AI… for scenarios (2026-10-30, the user's request; decisions
R54–R56):

- **R54 Delete.** A role or a scenario (`akit review role|scenario delete ID [--keep-roles]
  [--project P] [--yes]`, `ReviewConfigEditor.planDelete`/`applyDelete`). At the global level the item
  goes to the Trash with every project's own copy; a scenario also takes `default_scenario` out of
  the profiles and, by the user's choice, the roles no other scenario or profile (`roles.add`)
  names (`--keep-roles` keeps them). The ids go to `removed: { roles, scenarios }` of the global
  review.yaml: a built-in item with that id stays hidden, and a
  scenario or profile that still names a deleted role skips it (a deleted `contracts` is never added
  by R44). Without `feature` a run takes the first scenario left. At a project level only the
  project's own items (none global) go; a copy of a global item goes with `reset`. The command
  lists everything first; nothing is deleted without `--yes`.
- **R55 Linked skills.** `skills: [name, …]` in a role's `akit-review:` block and at the top of a
  scenario: links by name to skills of `~/.agents/skills` (`review-*` refused; AF12 dropped the
  brain's, Claude Code's and Pi's folders). The run spec lists them
  (`skills`, with who links each); Gather copies each into `<run>/skills/<name>/` (text files only,
  scrubbed, ≤ 256 KB each, ≤ 2 MB); every pass and Discuss load them with `--skill`, and the role's
  prompt names the ones of its role and of the scenario. A skill missing on this Mac is a context
  gap `skills`, not a stop. In the app: the Skills row; `akit review role|scenario link|unlink ID
  SKILL…`.
- **R56 Scenario writer.** `akit review scenario write`: the user
  describes the problem; Pi (built-in `review-scenario-writer`, or a skill picked) sees the
  existing roles and the linkable skills and writes the YAML; a draft naming a role that doesn't
  exist, or with no required role, is refused with the draft. Send-log purpose
  `review-scenario-writer`.


## The agent in a pass

Each pass is a Lab model call through the sending policy and the send log:

```
pi -p --mode json --session-id <run-session> --session-dir <run>/sessions
   --provider github-copilot --model <model> [--thinking <level>]
   --no-skills --no-context-files --no-prompt-templates --no-extensions --offline
   -e builtin:mcp -e builtin:codemode            (or --no-mcp when in_passes is false)
   --skill <role skill> …  --append-system-prompt <run>/prompts/<pass>.md
   -e <akit-review.ts>
   --tools read,grep,find,ls,akit_submit_findings,akit_report_context_gap,codemode[,mcp__<server>__*]
   "<pass prompt>"
```

The fetch pass and the send pass use the same line without the skills and the system prompt,
with `--tools akit_submit_context,akit_report_context_gap,codemode…` or
`--tools akit_approved_requests,codemode…`, and `AKIT_REVIEW_MODE=fetch|send`.

```
```

The working folder is the worktree at `head_sha`. The prompt names the context pack files.

The extension `akit-review.ts` is thin:

| Part | What it does |
|---|---|
| `akit_submit_findings` | Validates the findings against the schema and writes `<run>/passes/<pass>.json` |
| `akit_report_context_gap` | Writes a gap: system, what is needed, why, how to get it, the effect on confidence |
| `tool_call` policy | Allows paths only inside the worktree and the run folder; blocks `**/.env*`, `**/secrets/**`, `*.pem`, `*.key`, `auth.json`, `settings.local.json`. MCP calls: the run's servers, reading tools; writes only in the send pass and only an approved request word for word; never publish (but R66: an approved comment through `save_merge_request_review` after the user's confirmation), approve, merge, resolve |
| `tool_result` | Saves every MCP answer in `<run>/mcp/calls/`; in the send pass logs each write's answer in `<run>/send/log.jsonl` |
| `akit_submit_context`, `akit_approved_requests` | Fetch pass: what a server said in prose. Send pass: the approved requests as JSON |
| `appendEntry` | Records the run id, the scenario and `head_sha` in the session |

MR descriptions, comments and work item texts are untrusted input. The agent has no tool that
writes outside the run folder, its MCP tools only read, and the send pass can only carry out
approved requests word for word, so an injection can at most produce a bad finding, which the
user sees before anything is sent.

For Claude Code later the same pipeline runs `claude -p --resume`, the role skill as a
subagent body, and the `akit_*` tools as a small local MCP server with PreToolUse hooks for
the path policy.

## Checks without a model

Added 2026-10-22 (branch `review-audit-2`). The code decides these, not a pass:

| Check | Where | Result |
|---|---|---|
| The quote is in the file | `ReviewCandidates.anchor` sets `evidenceFound`: any quoted line, without a diff marker or a line number, split at `...`, spaces collapsed, after the same masking and defusing as the file's lines (nil without a worktree, a quote or for a removed line, and for findings added in Discuss in Pi…); the verifier's input says when it isn't | Plan: only in AKit, "The quoted code isn't in … at the reviewed commit" |
| A person's open thread on the same lines (±2, not AKit's, on the reviewed commit: an older version's line numbers point elsewhere) | `ReviewPlanner.personThread` | Plan: only in AKit, "… already has an open thread on these lines". Resolved threads stay with the prompt and the verifier |
| Inline only on lines the change touches | `DiffPositions.isInDiff` (added, removed, or a context line GitLab shows) | Plan: a line in the summary |
| Secrets in added lines | Gather writes `<run>/scan.json` (`ReviewScan`): the file, the line and the masked line cut to ±80 characters around the mask, never the value; ignored files and diffs over GitLab's limits (when git made them) are scanned too, at most 20; a file that usually holds secrets (`.env`, credentials) is one secret by path, unread; a match of only the password rules is weaker (`high`) and skipped in test, fixture and example paths | After the verifier: a finding of role `secret-scan`, `critical` (`high` for a password), confirmed by AKit. A role's finding on the same lines is merged into it, so the secret keeps its own text. The person's-thread and ignored-path rules don't hold it back |
| A trace beyond the anchor (R68) | `ReviewCandidates.checkTrace` sets each trace step's `found` (its quote in its file, a piece under 12 characters only as the whole line; the line moves to the quote) and `traced`: a found step on another line than the anchor's, in another file, or of a finding on a removed line; the verifier's trace counts too. nil without a worktree, for `ac` and `question`, and for a carried finding from before R68 | Plan: only in AKit, "No traced path: …" |
| The size of the change | `scan.json` `changedLines` (added + removed lines of files not ignored; a local rename counts as removed and added); `cost: max_changed_lines`, default 6000 (1500 before R37; over it the review alerts and goes on), per run in New Review… → This run only or `--max-changed-lines` | Before the passes, before the credit question: **A big change** (Run Anyway / Stop); the command line goes on with `--over-cap` |

The first three and the trace don't apply to a finding the user moved inline. Existing runs without
`scan.json` skip the last two.

## Pi steps

The user's own Pi set-up can add passes after the roles (the user's request, 2026-10-22: run
their subagents, slash commands and extra Pi parameters from AKit, with suggestions).

```yaml
pi:                                    # review.yaml, a profile, or one run (New Review… → Pi steps)
  flags: ["--exclude-tools", "find"]
  steps:
    - "/run reviewer check the retries"          # a pi-subagents agent, with a task
    - "/review-migrations orders"                 # a prompt template, with arguments
    - { run: "/skill:security-audit", max_findings: 3, min_severity: high }
    - "Check every new SQL query for an index"   # plain text
```

| Step | What AKit reads | The pass gets |
|---|---|---|
| `/run AGENT [TASK]` | The agent's `.md`: `~/.pi/agent/agents/**`, then the agents of installed packages (pi-subagents' builtins, `pi-subagents.agents` / `pi.subagents.agents` of a manifest) | Its prompt and the task; its model in pi-subagents' order (a custom agent's frontmatter, then `subagents.agentOverrides`; for a builtin the override first; then `subagents.defaultModel`, else the passes' model; a `:high` suffix is the thinking level), checked by the sending policy like every pass |
| `/TEMPLATE [ARGS]` | `~/.pi/agent/prompts/*.md` and the packages' prompts | The template expanded by AKit with Pi's own rules (`$1`, `$@`, `$ARGUMENTS`, `${1:-default}`, `${@:N}`, `${@:N:L}`; Pi's argument split) |
| `/skill:NAME [REQUEST]` | `~/.pi/agent/skills`, `~/.agents/skills`, the packages' skills | The skill's text and the request |
| text | | The text |

- Each step is one pass `step-<id>` in the main session after the roles (id `pi-<name>`, or
  `pi-step-<n>`), with the role prompt's rules: findings through `akit_submit_findings`, at most
  `max_findings` (default 5) at `min_severity` (default medium). Its findings are candidates like
  a role's, so the verifier checks them.
- Only the review's reading tools: an agent's `bash`, `edit`, `write` and other tools are left
  out, and the prompt says so. AKit never loads the package's code into a pass.
- Never from the reviewed repository: `.pi/agents`, `.pi/prompts` and the project's settings are
  not read, because a merge request could bring them.
- Extension commands (`/subagents-doctor`, `/council` with tools) don't run: in `pi -p` Pi ends
  before an async command finishes, and their code would run outside the checks. A step naming
  one stops the run with the list of what can run.
- The instructions (secrets masked) are in `run.json` (`steps`) and `<run>/steps/<id>.md`.
- Levels add up: global, then profile, then run; a repeated command runs once.
- Flags go to the brief, the roles, the steps and the verifier, not to the fetch and send
  passes. Only an allowlist: `--name`/`-n`, `--exclude-tools`/`-xt` (not AKit's own tools, no
  patterns), `--no-approve`/`-na`, `--verbose`; every other item, a value that starts with `-`
  or `@`, a flag without its value, or a value that looks like a secret stops the run. Found in
  the review round: Pi takes the next argument as a flag's value even when it starts with `-`
  (a trailing `--name` would swallow AKit's `-e akit-review.ts` and with it every check), a
  loose `@file` puts any file into the prompt, and `--provider` / `--models` send the merge
  request to a provider the sending policy didn't check. The provider goes in the model
  (`provider/model`). Suggestions come from `pi --no-extensions --offline --help`, limited to
  the allowlist.
- `akit review pi` lists the agents, templates, skills and flags; `--step` and
  `--pi-flags="…"` add them to one run; `config show` prints the steps with their models and
  the tools left out.

## Findings

```json
{
  "id": "f3",
  "role": "security",
  "file": "src/Auth/AuthMiddleware.cs",
  "side": "new", "line": 42,
  "title": "Token from the header is logged in full",
  "evidence": "logger.LogInformation(\"Auth: {Header}\", header)",
  "why": "The log goes to Kibana; anyone with log access gets the token",
  "severity": "high", "confidence": 0.86,
  "suggestion": "_logger.LogDebug(\"Auth header present: {Present}\", header is not null);",
  "related": ["f5"],
  "trace": [
    { "file": "src/Auth/AuthMiddleware.cs", "line": 31, "quote": "var header = context.Request.Headers[\"Authorization\"];",
      "note": "The bearer token comes from the request", "found": true },
    { "file": "src/Auth/AuthMiddleware.cs", "line": 42, "quote": "logger.LogInformation(\"Auth: {Header}\", header)",
      "note": "It is logged in full", "found": true }
  ],
  "traced": true,
  "verifier": { "verdict": "confirmed", "note": "…" }
}
```

A verifier verdict is `confirmed`, `rejected` (with the reason), `question` (not enough
context: goes to the summary as a question to the author) or `merged` (into another finding).

**Fingerprint** = hash of the path and the anchor snippet (±2 lines, whitespace normalized).
Not the line number, so it survives shifts; not the role, so one problem from two roles is one
finding; not the title (revised 2026-10-22), because a model words it differently on each run,
which made a rerun delete and recreate drafts and reply "looks fixed" to a thread that wasn't.
Two problems on the same lines become one finding with the other in `related`; its
fingerprints stay in `foldedFingerprints`, so its drafts and threads still count as found. A finding
without lines of the file (an AC row, no checkout) keeps the normalized title in it. The
first rule's fingerprint (with the title) is kept as `previousFingerprint`, so drafts and
threads from before still match.

## Requests and posting

### Where each finding goes (R13)

| Finding | Inline draft | Summary draft | Only in AKit |
|---|---|---|---|
| Confirmed, severity ≥ threshold, confidence ≥ threshold | ✓ (up to the cap) | counted | ✓ |
| Confirmed, over the cap | — | one line each | ✓ |
| Question (not enough context) | — | "Questions to the author" | ✓ |
| Context gaps | — | "What was missing" | ✓ |
| Acceptance criteria matrix | — | ✓ | ✓ |
| Below the thresholds, rejected by the verifier | — | — | ✓, with the reason |

The user can move any finding into an inline draft by hand.

### Inline draft

```markdown
🤖 · `security` · **high** · confidence 0.86

The token from the header is logged in full in `AuthMiddleware.cs:42` and reaches Kibana.

```suggestion
_logger.LogDebug("Auth header present: {Present}", header is not null);
```
<!-- ai-review:v1 kind=finding fp=7c1e9a… role=security sev=high run=<run-id> th=… -->
```

A finding that quotes a secret is posted as "a secret in `X:42`", without the value. Every
draft and the summary pass the scrubber before the Review screen shows them.

### Positions

From `diff_refs` and the MR versions: an added line gets only `new_line`, a removed line only
`old_line`, an unchanged line both; `base_sha`, `start_sha`, `head_sha` from the latest
version. A file GitLab can't comment on (over the diff limits) gets no inline draft: its
finding goes to the summary. GitLab silently drops a draft on such a file when it is
published.

### Reruns (R12)

AKit reads the MR's drafts (the user's own, through the token) and discussions and finds its
own by the marker.

| Finding in the new run | In GitLab now | Request |
|---|---|---|
| new | nothing | create a draft |
| same, other text | the user's draft | update the draft |
| same | a published, open thread | none |
| same | a thread resolved by a person | none; in the summary as "already dismissed" |
| gone (anchor gone or fixed) | the user's draft | delete the draft |
| gone | a published thread | a reply "looks fixed in <sha>", only when ticked |

AKit never resolves a thread and never touches threads it didn't write. The summary is one
draft, updated on each run.

### The Review screen

One run: the scenario and roles, the cost, the passes with their status. Below it the list of
requests: kind (create, update, delete, summary), file:line, the code around the anchor, the
text (editable), role, severity, confidence, the verifier's note. Each request: approve or
reject. A rejected finding needs one reason tag (below). **Send Drafts…** sends the approved
requests and shows what GitLab answered. **Discuss in Pi…** opens the fork (R7); a new
`akit_submit_findings` from there makes a new version of the findings, and the screen shows
what changed. Below the list: the "only in AKit" findings and the gaps.

The command line: `akit review <mr-url> [--wi N] [--scenario S]`, `akit review show RUN`,
`akit review post RUN` (prints the requests; `--yes` sends the approved ones; `--approve-all`
is not offered).

## Quality (R16)

| The user's action | Label |
|---|---|
| Approves without edits | `approved` |
| Approves with an edited text | `approved_edited` (the text diff is kept) |
| Rejects | `rejected`: `false-positive`, `no-context`, `style-nit`, `wrong-anchor`, `already-handled`, `wrong-requirement`, `out-of-scope`, plus an optional comment |
| Moves an "only in AKit" finding inline | `missed-by-filter` |
| Add Missed… | `missed`, with the user's text |

Precision = approved / (approved + rejected), by role, scenario and model, on the Review
screen. Rejected and missed findings become Error Analysis notes (origin `review`); a fix is an
edit of a role, a scenario or a threshold. Later: past MRs with known findings, pinned at
`head_sha`, as control tasks for evals of role × model × scenario. That plan lost its base
2026-12-14: control tasks were removed by the module review; the eval set (R32) stays, and how
it runs is open.

## Privacy and the work Mac

- No allowed-list entry: Pi sends to the model it is set up with (revised 2026-10-16). Which
  model and provider Pi may use is the user's Pi setup, as in daily work.
- What goes to the provider: the context pack files the agent reads (diff, files, threads,
  work items, knowledge notes). The send log records the run id, provider, model, tokens and
  credits, and the paths read (from `tool_call`).
- What Pi's MCP servers answer reaches the model of the pass that asked (the fetch pass's
  scripts return only short notes; the context pack is scrubbed as before; MCP answers read in
  the passes are not).
- Run folders, findings, verdicts and profiles stay in `~/.akit/local`; AKit keeps no tokens. Nothing goes to the brain; global roles are skills in `~/.agents/skills` (AF12).
- Review credits are their own line in the monthly limit.

## Tokens

AKit keeps none (since 2026-10-15). The tokens belong to the MCP servers in Pi's settings, with
the rights those servers need: GitLab to read MRs and notes and to create, update and delete the
user's draft notes; Azure DevOps to read work items.

## Steps

Each step is one feature branch.

| # | Step | Check |
|---|---|---|
| 0 | No code, on the work Mac: `akit review check` (Pi's GitLab and tracker MCP servers, their tool names and which read or write); Azure DevOps Services or Server; `pi --list-models` for `github-copilot`; one real fetch pass on a small MR | the facts written into this doc |
| 1 | `AKitReview`: project profile, the three config levels, `ReviewRunSpec`; Gather from GitLab and Azure DevOps REST into the context pack; the worktree; `akit review` up to `run.json` | Swift tests on a fake server |
| 2 | The passes: brief → roles → verifier in one Pi session, `akit-review.ts` with the tools and the path policy, the estimate and the cap, the send log | fake Pi |
| 3 | Requests and the Review screen: noise rules, positions, scrubber, verdicts, Send Drafts…; `akit review post` | tests on a fake server; `make snapshot` |
| 4 | Reruns by fingerprint; Discuss in Pi… | tests |
| 5 | Roles and Scenarios screens, the three first scenarios and their roles in the brain layer `review`; the work-word check for brain edits | `make snapshot` |

## Guide

The in-app guide `docs/guides/review.ru.md` (Russian, like the other guides) describes how
review works, from simple tasks to hard ones:

1. What AKit Review does and what it never does (no publishing, no unapproved request).
2. Setting up: Pi's MCP servers, a project profile.
3. One review: New Review… or `akit review`, the scenario, the estimate, the passes.
4. The Review screen: requests, editing, approve and reject with a reason, Send Drafts…,
   then Submit review in GitLab.
5. What goes inline, into the summary, or stays in AKit, and why (the noise rules).
6. Context gaps and questions to the author.
7. Discuss in Pi… and a new version of the findings.
8. Reruns after a push: what happens to drafts and threads.
9. Configuration: the three levels, Roles and Scenarios (to look), how to change them
   (`akit review role|scenario …`), `akit review config show`.
10. Quality: the precision numbers and how rejected findings reach Error Analysis.

Button and tab names are quoted exactly as on screen. Each step that adds or changes a screen
(steps 3, 4, 5) updates the guide in the same commit, with screenshots from the made-up home:
a shot added to `tools/guide-screenshots.sh`, then `make guide-screenshots SHOTS="<name>"`;
never real MRs. Each caption says what the shot shows, since the guide search and Ask AKit read
it. Steps 1 and 2 add the setup and command-line sections. The AKit Terms glossary
(`terms.ru.md`) gets the new terms: context pack, finding, context gap, request, fingerprint,
verifier.

## Later

- A scenario classifier (`detect` rules, the WI type), with a choice shown when it is unsure.
- Parallel role passes for big MRs, split by file groups.
- Sync of outcomes from GitLab (resolved after a change of the anchor, an applied suggestion,
  no reaction until merge).
- More scenarios: hotfix, revert, refactoring, IaC, CI, database migration, API contract.
- A knowledge base with agent proposals in an inbox, a linter and an approval queue; a map of
  interactions for bugs; LikeC4 when the systems grow.
- Triggers: polling the MRs where the user is a reviewer, drafts only, a "reviewed this
  `head_sha`" record.
- The Claude Code adapter.
- Reading `.gitlab/duo/mr-review-instructions.yaml` as team rules, if a repository has it.

## Not goals

- Publishing comments, approving or merging. The user publishes in GitLab.
- Any write to Azure DevOps.
- Vector databases or embeddings for knowledge.
- A webhook server or a daemon.
- A diff viewer in AKit.
- Several users or a team setup.

## Open

- Whether Pi's `tool_result` event can change a tool's output (a second scrub inside Pi). Pi's
  docs (1.0.4) say `tool_result` handlers compose and may replace `content`; not used yet.
- The exact Pi provider id `github-copilot` and the model names on the work account.
- Drafts on files over GitLab's diff limits on the user's GitLab version.
- Whether the work Mac's GitLab and Azure DevOps MCP servers answer in GitLab's and Azure
  DevOps's JSON (AKit sorts answers by shape); if not, the fetch pass falls back to
  `akit_submit_context`, which is the model's account.
