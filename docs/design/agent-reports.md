# Agent reports: what the agent wrote at the end of each task, for a whole period

Status: built 2026-11-20 (asked by the user the same day: an eval that goes through every session
of a chosen period of days and hours, finds what Pi writes at the end of a task, and gives one
report, because nobody can open every session; then an optional focus for the analysis, a
result that is simple and clear, and a simpler screen; after the first release: findings with a
severity, colors and a prompt that fixes each, and the screen that jumped up after Summarize).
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

## Open

- Compare two periods (did an AGENTS.md change make a section's points go away).
- A finding of `What to change` → a draft for Corrections or a layer edit.
