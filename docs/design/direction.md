# Direction: what every AKit module grows toward

Status: set by the user 2026-12-15 as requirements for every module: new designs and the module
review are checked against them. The goals are the user's. The principles are the ten ideas of
Valery Babushkin's talk on determinism in agent systems, which the user gave as the rules and
aims of evaluation. [Who does what](#who-does-what) and [Markers](#markers) were proposed the same
day and written down at the user's request; the two new markers went into the global `AGENTS.md`
with the user's go-ahead. How each module meets the rest is not designed yet ([Open](#open)).

## Goals

| # | Goal |
|---|---|
| G1 | Automation |
| G2 | Better signals from the system to the agent, so the agent sees where it makes mistakes |
| G3 | Better work through tests, types and strict contracts |
| G4 | Unknowns found, and marked in the task explicitly as unknown |

## Principles

| # | Principle |
|---|---|
| P1 | The model is for adapting, code is for rules. A model where a step needs interpretation, handles ambiguity or picks the next step; hard rules and checks go into deterministic code |
| P2 | A limit only in the prompt is a hope. The model may ignore a ban for a "better" solution, so limits, permissions and logic are enforced in code |
| P3 | Agents on one machine have the problems of distributed systems: parallel calls, long thinking, data races and lost answers bring race conditions and consistency problems |
| P4 | An agent loop isn't always needed. When the order of steps is known beforehand, plain code or a state machine is enough; a loop pays off when what is observed changes the plan |
| P5 | A classifier often beats a giant model. To pick from a finite set, or to sort a task quickly, a specialized classifier is cheaper, faster and doesn't mix things up |
| P6 | A model's action is only a proposal. Payments, data access and changes of state are done by outside code that checks the API contract, limits, permissions and the current state |
| P7 | No change after approval. Once the person approved an action, any material change of its parameters needs their approval again |
| P8 | Idempotency and stored state survive failures. After a timeout or a dropped connection the operation repeats with the same key; what was done and its status are recorded in the system of record, not in the conversation's memory |
| P9 | Properties and loops are tested without a model. Property-based tests and evals check invariants (limits, no duplicates, permissions) deterministically and cheaply, and keep control errors apart from model errors |
| P10 | Four questions at every step: which property of the model is needed; who picks the next step; which properties hold whatever the model decides; what confirms the result |

## Who does what

The goals are the whole system's, and it splits in two, along the boundary of agent-first.md
(AF8: the harness runs, AKit shows and switches). The harness — Pi or Claude Code with the
user's `~/.agents` (`AGENTS.md`, the guardrails engine, Pi extensions) — shapes and checks the
agent during a run. AKit measures after the run, over all sessions, and closes the loop.

| Goal | The harness, during a run | AKit, after it |
|---|---|---|
| G1 Automation | runs the task, the guardrails and their repair rounds | evaluates every session without the person |
| G2 Signals | delivers them: a repair round at the end of the run, a reminder at the start of the next session | produces them: each rule's verdicts over a period |
| G3 Tests, types, contracts | the guardrails check the diff | finds a pass claimed without its evidence |
| G4 Unknowns | the agent marks them | finds the unmarked ones |

## Markers

A marker is a fixed form the agent writes, so that code, not a model, can check a rule (P1, P5).
Markers live in the global `AGENTS.md`, which both harnesses load on every task; not in a skill,
which loads only when its description matches the task (`/akit-context` must also stay short).
A marker in the prompt is still a request (P2), so each one has its check in code: in the harness
at the end of the run, or in AKit after it.

Already in use: the final report's sections (`Agent decisions:`, `Autonomy improvements:`,
`Unknown unknowns:`, `Next steps:`), which Agent Reports reads without a model; the status markers
🔴 🟡 🟢 🔵; `@FIXME:` and `@NOTE:` in code; "unverified" and "gap" where a check didn't run; the
guardrails' `[rule] problem / why / fix`.

Added to `AGENTS.md` 2026-12-15, for the two most frequent findings of the saved agent reports
([agent-reports.md](agent-reports.md), "Starter rules"):

| Marker | Goal | Checked by code |
|---|---|---|
| `🟡 Unknown: <what> → <how to settle it>`, one line per unknown, in plans, notes and reports | G4 | the marker is there; an unverified claim without it is left to a classifier |
| a pass names its command and outcome in inline code: `make test` → 0 failed | G3 | the command against the session's tool calls and exit codes |

## Open

- Session evaluation with rules the person writes, the first place for G2 and G4:
  [agent-reports.md](agent-reports.md), "Rules of the evaluation".
- The Error Analysis simplification of the module review.
- Ideas from Uber's skill evaluation, kept for later: [agent-reports.md](agent-reports.md),
  "Ideas from Uber's skill evaluation".
- Proposed: a design doc answers P10's four questions for each step that uses a model.
