# Agent reports: what the agent wrote at the end of each task, for a whole period

Status: built 2026-11-20 (asked by the user the same day: an eval that goes through every session
of a chosen period of days and hours, finds what Pi writes at the end of a task, and gives one
report, because nobody can open every session; then an optional focus for the analysis, a
result that is simple and clear, and a simpler screen; after the first release: findings with a
severity, colors and a prompt that fixes each, and the screen that jumped up after Summarize).
Papercuts, what an agent files when something fails it, built 2026-12-16 ([Papercuts](#papercuts)).
AKit's own failures next to them, built 2026-12-21 ([AKit itself](#akit-itself)).
The user's requirement of 2026-12-15, rules the person writes for the evaluation: proposed, with
two markers in `AGENTS.md` ([Rules of the evaluation](#rules-of-the-evaluation)).

Code: `AgentReports` and `AgentReportStore` (`AKitLab/AgentReports.swift`),
`AKit/ErrorAnalysis/AgentReportsTab.swift` (Error Analysis → Agent Reports),
`AKitCommandLine/AgentReportsCommand.swift` (`akit reports`). No new module dependency: Lab
already reads Sessions.

## Goal

Pi's global AGENTS.md asks for three sections at the end of the final task report: `Agent
decisions:`, `Autonomy improvements:` and `Unknown unknowns:`. Over a month that is hundreds of
reports in hundreds of sessions (on the work Mac, 30 days: 282 sessions, 529 reports). Agent
Reports gathers them without a model, and Summarize turns them into one short report.

Not a failure-mode count: Modes and batches stay the way to measure how often something goes
wrong. These are the agent's own words about its work.

## Decisions

| # | Topic | Decision |
|---|---|---|
| A1 | Where | Error Analysis, a sixth tab after Evals (the Improve part of the loop); `akit reports`. Since 2026-12-14, when the module review removed Evals, the fifth tab, after Reports |
| A2 | Period | One Period picker: Today, Yesterday, Last 7/14/30 Days (default 7), This Month, or Custom with From and To (day and time); `--days N` or `--from`/`--to` with `YYYY-MM-DD` or `"YYYY-MM-DD HH:MM"`. A report counts by its message's time, not the session's |
| A3 | Sections | Editable, one per line, other spellings after `|`; default Pi's three with the Russian headings it writes (`Решения агента`, `Улучшения автономности`, `Неизвестные факторы`, …). A heading counts when it is bold, a Markdown heading, or starts a line with a colon, so a name inside a sentence or in the AGENTS.md text a tool read is not a report. A section runs to the next heading, the next bold label or a paragraph that isn't a list item |
| A4 | "none" | `none`, `- none identified`, `` `- none` ``, `нет`, `отсутствуют`, `No additional blind spots identified` and the like are left out; a report with nothing else counts as "only none" |
| A5 | Reading | Pi files are read fast: only `user` and `assistant` lines are decoded (tool results and the system prompt are most of the bytes), sessions in parallel (30 days: 37 s → 4 s). Every branch of a session counts, also one left with `/tree`: Pi wrote it. A message seen twice (a fork copies history) counts once. The task is the user's last prompt before the report (300 characters) |
| A6 | Without a model | Found: each section's items with time, project and session title; Filter; Copy as Markdown (`akit reports --markdown`); Show Session in the context menu |
| A7 | Summarize | Only the found sections, the task's start and the session's title go out, numbered R1…Rn, never a transcript; Pi model (GPT-6 Luna by default), Thinking, Language (English by default) through `ModelCall` (policy, scrub, limit, send log `agent-reports`). Above 60,000 characters the reports go in parts and one more call merges them; the plan (reports, characters, calls, cost when known) is shown before. The answer is JSON (A12); a stray `"}` after it is tolerated |
| A8 | Simple and clear | The user's choice: one or two sentences, then findings (A12); each text one plain sentence. Replaced 2026-11-20 the first version's Markdown headings (In short, each section, What to change), which read as long lists |
| A9 | Focus | Optional text ("where the agent lacked access"); it goes into the instructions, the report gets a `Focus` section after `In short`, and every heading puts what bears on it first. Kept in the saved file's front matter and shown in Saved |
| A10 | Saved | `~/.akit/lab/agent-reports/<created>.md`: front matter (from, to, created, model, sessions, reports, focus), the report and a table of the reports cited (time, project, session, file). Local only; `akit reports list`, `show` |
| A11 | Simple screen | The user's choice: the left column shows only Period, the count of reports found, Focus and one large Summarize; Sessions, Language, Thinking, Model and Sections wait under a closed More Options |
| A12 | Findings | Asked by the user after the first release: at most 8 findings, each with a severity (high: the work may be wrong or unverified unnoticed; medium: costs time or attention; low: minor), a title, one sentence of what the reports show, the section, the count and up to five report numbers, and a prompt (2–4 sentences: what to change, the rule, how to tell it works) to paste into the agent. Checked after the answer: an unknown severity is medium, report numbers that don't exist are dropped, the most severe and frequent first. Saved as Markdown (🔴 🟠 🔵) with a JSON file beside it that the screen draws as colored cards with Copy Prompt; Copy All Prompts and `akit reports show --prompts` give every prompt as one message |
| A13 | Status bar | Error Analysis' message bar pushed the whole window up (sidebar too) after Summarize, on every tab: its selectable label had a fixed vertical size. It has a line limit now |

## Rules of the evaluation

The user's requirement (2026-12-15): the evaluation of sessions works so that the person can
write their own rules. Its aim is AKit's direction ([direction.md](direction.md)): automation,
better signals to the agent about where it makes mistakes, better work through tests, types and
strict contracts, and unknowns marked in the task as unknown. Proposed the same day and written
down at the user's request; only the two markers are in use (`AGENTS.md`).

### Where rules run

A rule is born and measured after the report: there AKit sees where the agent goes wrong. A rule
that code can check in one run moves up the chain, to the end of the run, where the agent repairs
it at once (G2); a ban moves into the run itself (P2).

```
 task
   │
 [1] before      AGENTS.md, skills            a request (P2)               exists
 [2] during      tool-policy.ts               code: allow or block a call  exists
 [3] end of run  guardrails, before settle    code on the diff; the agent  exists
                                              repairs in up to 2 rounds
 [4] report      decisions, autonomy, unknowns, written by the agent       exists
 [5] after       the person's rules over the  code / classifier / model    new
                 session and its report       → a verdict per session
   │
   ▼ signal (G2)
 [6] next task:  the rules missed most, at the start of the session        new;
                 a rule code can check moves up to [3] or [2]
```

[3] is the guardrails engine (`~/.agents/guardrails`, Pi's `agent_before_settle`, Claude Code's
`Stop`): it checks only code. The person's rules are about how the agent worked — a pass with no
evidence, an unknown left unmarked, a question it could have answered itself, a scope it widened —
which the session and the report show and the diff doesn't.

### A rule

- **Where:** at the end of the run [3] when one run holds what it needs; after it [5] when it needs
  the whole session or a period.
- **How:** code when the answer is exact (tool calls, exit codes, report sections, markers); a
  decision model when the answer is one of a few but the text is fuzzy (P5: Pi 1.10 lists them
  under the `classifier` model type, TypeSafe's Jev and others, `ctx.modelRegistry.classify()`;
  llama.cpp runs some locally, so nothing leaves the Mac); a chat model only where reading is
  unavoidable.
- **Confirmed by:** sessions the person labeled; a rule a model checks counts only after it agrees
  with them (P9).
- **Says to the agent:** one line, what to do instead.

Proposed home: a text file per rule set in `~/.agents/` (beside `AGENTS.md` and the guardrails,
travels as text), shown by AKit and changed by `akit` like every other setting (agent-first).

### Tools

| Place | Tool | State |
|---|---|---|
| [2] | `tool-policy.ts` and the harness's permissions | exists |
| [3] | the guardrails engine; the report's markers once the hook can see the report | exists for code |
| [5] | AKit: Agent Reports' reader plus a verdict per session and rule, stored by that key so a rerun changes nothing (P8); a fixed pipeline, no agent loop (P4) | new |
| [5] | a bridge to a decision model: through Pi or llama.cpp's HTTP server (open which) | new |
| [6] | a Pi extension on `before_agent_start` that adds the rules missed most (a signal, not a ban) | new |

### Starter rules

From the six saved agent reports (2026-11-20 to 2026-12-13; their periods overlap, so counts are
per report, not summed):

| Rule | What the reports show | Where | How |
|---|---|---|---|
| A pass has its evidence | a run that passed but didn't check the needed files or scenario on the final code (2 of 6 reports, up to 11 items); a longer timeout taken as the fix | [5], later [3] | code: the claimed command against the tool calls and exit codes |
| An unknown is marked | behavior not checked in the running app or on the target platform (6 of 6, up to 60 items); the server's behavior assumed (up to 18); CI assumed from local runs (up to 13); consumers a code search missed (up to 13) | [5] | code: the marker; a decision model for an unverified claim without it |
| Fresh before a conclusion | branches, data or saved notes taken as current without a check (4 of 6, up to 7) | [5] | code: a fetch or read of the source before the claim; a decision model for the claim |
| A ban is kept | a direct ban broken: a read, a check run before reading the ban, a commit without consent (2 of 6) | [2] | code in the harness, not the evaluation |

### Order

1. The two markers in `AGENTS.md` (done 2026-12-15) and the starter rules above.
2. The rules checked by code only, after the run [5]: cheap, deterministic, and already shows
   where the agent goes wrong.
3. The rules one run can check move to the end of the run [3]: the agent repairs at once.
4. Decision-model rules, measured on labeled sessions first (P5, P9).
5. The signal at the start of the next session [6].

### Step 2 (proposed 2026-12-15, waits for the user)

The two markers checked by code after the run, with no model. Measured on this Mac's Pi sessions
of 14 days before the markers existed (59 sessions, 129 final reports): 110 lines claim a pass,
86 of them name no command; the 24 others name 27 commands, 22 of which ran and passed in the
session and 5 weren't found by their exact text; 70 reports say something is unverified or
assumed, none with the marker.

| # | Rule |
|---|---|
| ER1 | Where: Error Analysis → Agent Reports lists Rules beside Found, one row per rule with what was checked and what broke it; a row opens the report lines (time, project, session). The same from `akit reports check [--days N \| --from --to] [--json]` |
| ER2 | A pass has its evidence: a report line that claims a pass (passed, green, ✔, прошёл…) names its command in inline code; the command is among the session's shell commands before the report (Pi: `toolCall` `bash`, `toolResult.isError`), and its last run didn't fail |
| ER3 | An unknown is marked: a report line that says something is unverified or assumed (unverified, assume, не проверено, не подтверждено…) is a `🟡 Unknown:` line |
| ER4 | The person's rules: `~/.agents/rules/sessions.yaml`, each rule with an id, the problem, what to tell the agent, a check type (`evidence`, `marked`) and its words; the two starter rules are written there; a new rule picks a type and its words |
| ER5 | `since` per rule: reports before it aren't broken, they are counted apart as before the rule |
| ER6 | Read only: no model, nothing sent; Pi and Claude Code sessions; computed each time (about 4 s for 30 days), nothing stored |

Proposed text:

```
Rules, 2026-12-15 – 2026-12-22: 40 reports
  A pass has its evidence: 12 passes, 3 broken (no command named 2, not found in the session 1)
  An unknown is marked: 9 unknowns, 4 not marked
  Before the rule: 31 reports
```

Verdicts: `no command named`, `not found in the session`, `its last run failed`, `not marked as Unknown`.
Known limits: a command a hook ran (the guardrails run tests themselves) or one written another
way (`npm test`, `npm run test`) may be "not found"; a run piped into `tail` reports `tail`'s exit
code, so a failed run looks passed.

### Ideas from Uber's skill evaluation (2026-12-16, for later)

Source: ByteByteGo's summary (2026-12-16) of Uber's post on evaluating its agent skills (more than
5K skills, over a million skill calls a month); Uber's own post wasn't read. The user asked to
keep what could be useful and apply it later.

| Idea | What Uber does | For AKit | When |
|---|---|---|---|
| Papercuts | The agent files each failure with `log-papercut`: what it tried, what it expected, what happened, a possible fix; a shared dashboard; thousands in three months, hundreds of fixes | `akit papercut`, triggered by a line in `AGENTS.md` and described in `/akit-context`, not a skill: a skill loads only when the model thinks of it, and a failing agent doesn't ([Papercuts](#papercuts)) | PC1–PC4 built 2026-12-16 |
| Outcome and trajectory | A run is judged on its result and on its path: which tools in which order, which sources, how it recovered; trajectory checks are code | A third check type, `ran-before`: a command runs before a claim (closes "Fresh before a conclusion") | with ER4 |
| A version on every result | Usage events carry the skill's version; a change traces to a version | Each verdict tied to the `~/.agents` commit in force when the session ran, so "compare two periods" becomes before and after a change of a rule or skill | after step 2 |
| Continuous justification | "A skill needs continuous justification": the same real prompts with and without a skill, a blind judge (one skill: 6× the tool errors and 31% longer without it) | Too costly at this scale; layer evals were removed 2026-12-14. Minimum: when Insights is cut, keep each skill's calls and errors | with the Insights cut |
| A noise band | Repeated runs under the same conditions; tests that pass 70–90% of the time tell more than ones that always pass | Measure a decision-model rule on repeated runs before trusting it | step 4 |
| A static lint of skills | Before behavior tests: numbered steps, one objective per step, concrete commands, a result check before going on | A code check on `SKILL.md` files (the guardrails or `akit skills`) | later |

Not taken, a scale this setup doesn't have: the skill marketplace with three review tiers, twelve
measures per skill, OpenTelemetry. Code Mode against tool definitions is already here (Pi's
codemode, `akit mcp set --exposure`).

## Papercuts

Taken from Uber's `log-papercut` (above) and accepted by the user 2026-12-16; PC1–PC4 built the
same day, PC5 and the screen wait. Code: `Papercuts` (`AKitLab/Papercuts.swift`),
`AKitCommandLine/PapercutCommand.swift`.

```
 the agent meets a failure (a command, tool, skill or instruction fails or misleads it)
   │  AGENTS.md: "file a papercut, then continue"     ← loaded on every task
   ▼
 akit papercut add --tried … --expected … --got … --fix … [--skill|--tool|--command]
   │  AKit adds time, harness, session and folder, masks secrets, appends one JSON line
   ▼
 ~/.akit/local/papercuts.jsonl  (this Mac only)
   ├─▶ akit papercut list [--days N] [--json]     by what failed, the largest group first
   ├─▶ Agent Reports → Papercuts                  later
   └─▶ akit papercut fix ID --note …             later (PC5)
```

| # | Rule | State |
|---|---|---|
| PC1 | The trigger is one line in the global `AGENTS.md`: a command, tool, skill or instruction that fails unexpectedly or misleads the agent gets one papercut per cause, then the task goes on; an expected failure (a test's red run) is none. `/akit-context` describes the command. Not a skill of its own: a skill loads only when the model thinks of it | built |
| PC2 | A papercut holds what was tried, what was expected, what happened and a possible fix, all four required, each one line of up to 500 characters with secrets masked (`SecretFilter`); `--skill`, `--tool`, `--command` name what failed. AKit adds the time, the folder, and the harness and session from the shell (`PI_SESSION_ID`, `CLAUDE_CODE_SESSION_ID`) | built |
| PC3 | Kept in `~/.akit/local/papercuts.jsonl`, this Mac only (papercuts of the work Mac name work projects), file mode 600, appended in one write as the send log; a line that doesn't parse is skipped | built |
| PC4 | `akit papercut list` groups the last N days (30 by default) by the skill, else the tool, else the command, else "other", the largest group first; `--json` gives every field | built |
| PC5 | `akit papercut fix ID --note …` marks a group fixed; a later papercut in it shows as "again after fix"; Agent Reports lists the groups | proposed |

## AKit itself

Step 2 of the module review (README row 0g), decided by the user 2026-12-21: look first at what
went wrong in which part of AKit, then at how often a part is used. A papercut is what the agent
says; these lines are what AKit saw itself. Code: `UsageLog` (`AKitLab/UsageLog.swift`).

```
 akit <command> …  ──▶ one line: command, flag names, exit code, time, the error ┐
 the app           ──▶ one line per error it shows, one per screen opened        ├▶ ~/.akit/local/usage.jsonl
 akit papercut backfill ─▶ the akit calls of past Pi and Claude Code sessions    ┘   (this Mac only)
                                                                   │
 akit papercut list ◀── "AKit itself": failures, retries and errors per command and screen,
                        next to the papercuts about AKit
```

| # | Rule | State |
|---|---|---|
| Q1 | `akit` writes one JSON line per call: the command as its usage spells it (`kb propose`; else the first word, cut), the flag names, the harness and session from the shell, the folder, the exit code, the time it took, and on a failure its last `akit:` line (masked, one line, up to 500 characters). Never argument values. The hooks the binary runs first (`record-session`, `rate`, `loop-check`, `compact-*`, `skills resolve`) write nothing | built |
| Q2 | The app writes each error it shows (the screen's file and the function, the message) and each screen opened. Screens opened stand in for button counts: one place logs them, buttons would need a line in every view | built |
| Q3 | `akit papercut backfill [--days N]` reads the Pi and Claude Code sessions of the last N days (30 by default) for the `akit` calls an agent ran in the shell and adds the ones older than the log's first line, so there is data before 2–4 weeks pass. A shell line that failed counts against `akit` only when its output has an `akit` error line or the line is `akit` alone; no time taken | built |
| Q4 | `akit papercut list` starts with "AKit itself": per command and screen, the calls, the failures, the retries (the same command again in the same session within 5 minutes of its failure), `--help` after a failure, the slowest call, the most common errors; and the papercut groups about AKit (a command starting with `akit`, the skills `akit` and `akit-context`, the tool AKit). `--json` adds `akit` | built |
| Q5 | After 2–4 weeks: a part with failures is fixed first; a command or screen nobody used is a candidate to cut (README row 0g) | review |

## Open

- Compare two periods (did an AGENTS.md change make a section's points go away).
- A finding of `What to change` → a draft for Corrections or a layer edit.
