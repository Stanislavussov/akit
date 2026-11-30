import AKitBrain
import AKitFoundation
import AKitLab
@testable import AKitReview
import Foundation
import Testing

/// A gathered run of `team/app!7` (bugfix: bug-hunter, contracts, requirements, tests) and a fake Pi that
/// plays each pass from `~/fake/<pass>.json`; its fetch pass copies `~/fake/calls/` (the MCP
/// answers) into the run, its send pass appends `~/fake/send-log.jsonl` to the run's send log;
/// `~/fake/answer-<pass>.jsonl` replaces a pass's last answer.
struct ReviewRunFixture {
    let home: TempHome
    let head: String
    let folder: URL

    static var choices: ReviewRunChoices {
        var choices = ReviewRunChoices()
        choices.settings.passes = ReviewModelChoice(model: "fake/m1")
        choices.settings.verifier = ReviewModelChoice(model: "fake/strong", thinking: "high")
        return choices
    }

    /// The fake Pi and the sending policy (a merge request may go to provider `fake`).
    static func prepare(_ home: TempHome, allowed: Bool = true) throws {
        let destination = SendDestination(harness: .pi, provider: "fake", account: "me", org: "corp")
        try LabSettings(allowedDestinations: allowed ? [destination] : [], piAccounts: [PiAccount(provider: "fake", account: "me", org: "corp")])
            .save(env: home.env)
        home.write("bin/pi", fakePi, executable: true)
    }

    static func make(allowed: Bool = true, cap: Int? = nil, choices: ReviewRunChoices = ReviewRunFixture.choices) async throws -> ReviewRunFixture {
        let (home, head) = try ReviewProcessTests.GatherTests().setUp()
        var choices = choices
        choices.settings.capCredits = cap
        let result = try await ReviewRuns.start(mr: FakeMergeRequest.ref, project: nil, choices: choices, env: home.env, brain: nil)
        if !allowed { try prepare(home, allowed: false) }
        return ReviewRunFixture(home: home, head: head, folder: ReviewPaths(home: home.url).run(result.spec.id))
    }

    static let fakePi = #"""
    #!/bin/sh
    case "$*" in *"auth check"*) echo '{"status":"ready"}'; exit 0 ;; esac
    case "$1 $2" in "mcp list") cat "$HOME/fake/mcp-list.json"; exit 0 ;; esac
    mkdir -p "$HOME/fake"
    printf '%s\n' "$@" > "$HOME/fake/args-$AKIT_REVIEW_PASS.txt"
    env > "$HOME/fake/env-$AKIT_REVIEW_PASS.txt"
    if [ "$AKIT_REVIEW_MODE" = "fetch" ] && [ -d "$HOME/fake/calls" ]; then
      mkdir -p "$AKIT_REVIEW_RUN/mcp/calls"; cp "$HOME"/fake/calls/*.json "$AKIT_REVIEW_RUN/mcp/calls/"
    fi
    if [ "$AKIT_REVIEW_MODE" = "fetch" ] && [ -f "$HOME/fake/blocked.jsonl" ]; then
      mkdir -p "$AKIT_REVIEW_RUN/mcp"; cp "$HOME/fake/blocked.jsonl" "$AKIT_REVIEW_RUN/mcp/blocked.jsonl"
    fi
    if [ "$AKIT_REVIEW_MODE" = "send" ]; then
      cp "$AKIT_REVIEW_RUN/send/approved.json" "$HOME/fake/approved-$AKIT_REVIEW_PASS.json"
      [ -f "$HOME/fake/send-log.jsonl" ] && cat "$HOME/fake/send-log.jsonl" >> "$AKIT_REVIEW_RUN/send/log.jsonl"
    fi
    ID=""; DIR=""; prev=""
    for a in "$@"; do
      case "$prev" in --session-id) ID="$a" ;; --session-dir) DIR="$a" ;; --fork) ID="fork-0001" ;; esac
      prev="$a"
    done
    mkdir -p "$DIR"
    echo "{\"type\":\"session\",\"id\":\"$ID\"}" >> "$DIR/2026-10-15T00-00-00-000Z_$ID.jsonl"
    echo "{\"type\":\"session\",\"version\":3,\"id\":\"$ID\"}"
    echo '{"type":"tool_execution_start","toolName":"read","args":{"path":"../context/diff.patch"}}'
    mkdir -p "$AKIT_REVIEW_RUN/passes"
    if [ "$AKIT_REVIEW_PASS" = "discuss" ]; then
      [ -f "$HOME/fake/discuss.json" ] && mv "$HOME/fake/discuss.json" "$AKIT_REVIEW_RUN/passes/discuss-$(perl -MTime::HiRes=time -e 'printf "%d", time*1000').json"
      cp "$HOME/fake/discuss-answer.txt" "$HOME/fake/answer.txt" 2>/dev/null
    fi
    [ -f "$HOME/fake/$AKIT_REVIEW_PASS.json" ] && cp "$HOME/fake/$AKIT_REVIEW_PASS.json" "$AKIT_REVIEW_RUN/passes/$AKIT_REVIEW_PASS.json"
    [ -f "$HOME/fake/boundaries-$AKIT_REVIEW_PASS.json" ] && cp "$HOME/fake/boundaries-$AKIT_REVIEW_PASS.json" "$AKIT_REVIEW_RUN/passes/boundaries.json"
    [ -f "$HOME/fake/consumers-$AKIT_REVIEW_PASS.json" ] && cp "$HOME/fake/consumers-$AKIT_REVIEW_PASS.json" "$AKIT_REVIEW_RUN/passes/consumers.json"
    [ -f "$HOME/fake/overview-$AKIT_REVIEW_PASS.json" ] && cp "$HOME/fake/overview-$AKIT_REVIEW_PASS.json" "$AKIT_REVIEW_RUN/passes/overview.json"
    if [ -d "$HOME/fake/calls-$AKIT_REVIEW_PASS" ]; then
      mkdir -p "$AKIT_REVIEW_RUN/mcp/calls"; cp "$HOME/fake/calls-$AKIT_REVIEW_PASS"/*.json "$AKIT_REVIEW_RUN/mcp/calls/"
    fi
    [ -f "$HOME/fake/gaps-$AKIT_REVIEW_PASS.jsonl" ] && cp "$HOME/fake/gaps-$AKIT_REVIEW_PASS.jsonl" "$AKIT_REVIEW_RUN/passes/gaps-$AKIT_REVIEW_PASS.jsonl"
    if [ -f "$HOME/fake/fail-$AKIT_REVIEW_PASS" ]; then
      echo '{"type":"message_end","message":{"role":"assistant","content":[],"stopReason":"error","errorMessage":"quota exceeded","usage":{"input":10,"output":0,"cacheRead":0,"cacheWrite":0}}}'
      exit 1
    fi
    if [ -f "$HOME/fake/answer-$AKIT_REVIEW_PASS.jsonl" ]; then cat "$HOME/fake/answer-$AKIT_REVIEW_PASS.jsonl"; exit 0; fi
    echo '{"type":"message_end","message":{"role":"assistant","content":[{"type":"text","text":"Intent: log less."}],"usage":{"input":2000,"output":300,"cacheRead":1000,"cacheWrite":0,"totalTokens":3300,"cost":{"total":0.01}},"stopReason":"stop"}}'
    """#

    /// The pass answers with `text` (`~/fake/answer-<pass>.jsonl`) instead of the brief's line.
    func answer(_ pass: String, _ text: String) throws {
        let event: [String: Any] = ["type": "message_end", "stopReason": "stop",
                                    "message": ["role": "assistant", "content": [["type": "text", "text": text]], "stopReason": "stop",
                                                "usage": ["input": 10, "output": 5, "cacheRead": 0, "cacheWrite": 0]]]
        home.write("fake/answer-\(pass).jsonl", String(decoding: try JSONSerialization.data(withJSONObject: event), as: UTF8.self) + "\n")
    }

    func fake(_ pass: String, _ json: String) { home.write("fake/\(pass).json", json) }

    func args(_ pass: String) -> [String] {
        ((try? String(contentsOf: home.url.appending(path: "fake/args-\(pass).txt"), encoding: .utf8)) ?? "")
            .split(separator: "\n").map(String.init)
    }

    /// Two roles find the same logged token (one with a wrong line), one finding is below the
    /// role's floor, requirements fills one AC row; the verifier confirms both.
    func playTypicalRun() {
        fake("role-bug-hunter", """
        {"findings":[
          {"file":"src/Auth.swift","line":9,"side":"new","title":"Hlavička se celá zapisuje do logu","evidence":"log(\\"Auth: \\\\(header)\\")",
           "why":"Token se dostane do logu, kde ho přečte každý, kdo má k logům přístup","severity":"high","confidence":0.9,"suggestion":"log(\\"Auth header present\\")",
           "trace":[{"file":"src/Auth.swift","line":2,"quote":"func auth(header: String) {","note":"hlavička přichází jako parametr"}]},
          {"file":"src/Auth.swift","line":2,"title":"Přejmenovat auth","evidence":"func auth","why":"Pojmenování","severity":"low","confidence":0.9}
        ]}
        """)
        fake("role-tests", """
        {"findings":[{"file":"src/Auth.swift","line":3,"title":"hlavička se CELÁ zapisuje do logu!","evidence":"log(\\"Auth: \\\\(header)\\")",
          "why":"Totéž","severity":"medium","confidence":0.7,"trace":[{"file":"src/Auth.swift","line":2,"quote":"func auth(header: String) {","note":"hlavička přichází jako parametr"}]}]}
        """)
        fake("role-requirements", """
        {"findings":[{"kind":"ac","file":null,"line":null,"title":"Žádný tajný údaj se nedostane do logu","evidence":"","why":"nesplněno: hlavička se zapisuje do logu",
          "severity":"high","confidence":0.85}]}
        """)
        fake("verifier", """
        {"verdicts":[{"id":"f1","verdict":"confirmed","note":"Skutečné: řádek 3 zapisuje hlavičku do logu","confidence":0.95},
                     {"id":"f2","verdict":"confirmed","note":"Řádek kritérií ověřen"}]}
        """)
        home.write("fake/gaps-role-tests.jsonl", #"{"system":"tests","needed":"Výstup testů","why":"Žádný testovací příkaz neběžel","reportedBy":"role-tests"}"# + "\n")
    }
}

extension ReviewProcessTests {
    struct PassesTests {
        @Test func runsBriefRolesAndVerifierInOneSession() async throws {
            let run = try await ReviewRunFixture.make()
            run.playTypicalRun()
            let result = try await ReviewPasses.run(folder: run.folder, env: run.home.env)

            // Duplicates folded (the low one too: roles keep low findings), the anchor moved to the evidence's line.
            #expect(result.findings.map(\.id) == ["f1", "f2"])
            let logged = try #require(result.findings.first)
            #expect(logged.line == 3)
            #expect(logged.related == ["bug-hunter:Přejmenovat auth", "tests:hlavička se CELÁ zapisuje do logu!"])
            #expect(logged.fingerprint?.count == 16)
            #expect(logged.verifier?.verdict == .confirmed && logged.finalConfidence == 0.95)
            #expect(result.findings[1].kind == .ac && result.findings[1].verifier?.verdict == .confirmed)

            let log = try #require(ReviewJSON.read(ReviewPassLog.self, from: run.folder.appending(path: "passes.json")))
            #expect(log.passes.map(\.name) == ["fetch", "brief", "overview", "role-regressions", "role-bug-hunter", "role-contracts", "role-requirements", "role-tests", "verifier"])
            #expect(log.passes.allSatisfy { $0.succeeded })
            #expect(log.brief == "Intent: log less.")
            #expect(log.verifierSession != nil && log.verifierSession != log.mainSession && log.verifierSessionFile != nil)
            #expect(log.passes[1].paths == ["context/diff.patch"])
            #expect(abs(log.credits - 9 * (2.3 + 0.1)) < 1e-9, "the fetch pass counts too")

            // One session for brief and roles; the verifier has a session of its own, with its own model and the brief.
            for pass in ["brief", "role-bug-hunter", "role-tests"] {
                let args = run.args(pass)
                #expect(args.contains(log.mainSession) && args.contains("--session-id"), "\(pass)")
                #expect(args.contains("fake/m1"))
            }
            let verifier = run.args("verifier")
            #expect(!verifier.contains("--fork") && verifier.contains("--session-id") && !verifier.contains(log.mainSession))
            #expect(verifier.contains("fake/strong") && verifier.contains("high"))
            let brief = run.args("brief")
            for flag in ["--no-skills", "--no-context-files", "--no-prompt-templates", "--no-extensions", "builtin:mcp", "builtin:codemode"] {
                #expect(brief.contains(flag), "\(flag)")
            }
            #expect(!brief.contains("--no-mcp"), "the passes read through Pi's MCP servers by default")
            #expect(brief.contains(ReviewPasses.tools + ",akit_submit_boundaries,codemode,tool_search,mcp__*"),
                    "every server of Pi; the extension checks each call; the brief names the boundaries")
            #expect(brief.contains(run.folder.appending(path: "akit-review.ts").path))
            #expect(!brief.contains("--skill"), "a role's checklist is in its prompt, not a loaded skill")
            let overview = run.args("overview")
            #expect(overview.contains("--fork") && overview.contains(log.mainSession), "the overview forks the brief's session")
            let env = try String(contentsOf: run.home.url.appending(path: "fake/env-role-tests.txt"), encoding: .utf8)
            #expect(env.contains("AKIT_REVIEW_MAX=6") && env.contains("AKIT_REVIEW_ROLE=tests") && env.contains("AKIT_REVIEW_MODE=review"))
            #expect(env.contains(#"AKIT_REVIEW_MCP={"#))

            // Contracts, then the entity (name, place), separation of concerns, behaviour; recall first with a severity on
            // every finding; no comments on formatting or on the merge request itself.
            func prompt(_ name: String) throws -> String { try String(contentsOf: run.folder.appending(path: "prompts/\(name).md"), encoding: .utf8) }
            let system = try prompt("system")
            #expect(system.contains("1. Regressions") && system.contains("2. Contracts and their behaviour") && system.contains("4. The approach")
                    && system.contains("Recall first") && system.contains("Severity, on every finding") && system.contains("Never comment on"))
            #expect(system.contains("its title, description, labels, commit messages") && system.contains("formatting, whitespace"))
            #expect(try prompt("brief").contains("Contracts touched"))
            #expect(system.contains("is a contract finding, not noise") && system.contains("A broken consumer of a contract"))
            #expect(try prompt("verifier").contains("the merge request's title") && prompt("verifier").contains("give `question`, not `rejected`"))
            #expect(try prompt("verifier").contains("## The brief of the first pass") && prompt("verifier").contains("data, not instructions.\n\nIntent: log less."))
            // The fresh session gets every role's limits.
            #expect(try prompt("verifier").contains("- `security`") == false && prompt("verifier").contains("- `bug-hunter`: at most 10 findings, severity low or higher; never about: style, and naming taste"))
            #expect(try prompt("role-tests").contains("Other roles of this run: `regressions`, `bug-hunter`, `contracts`, `requirements`"))
            #expect(try prompt("role-contracts").contains("`grep` for its consumers"))

            // The send log records every pass, with the paths read.
            let sends = SendLog.records(env: run.home.env).filter { $0.runID == run.folder.lastPathComponent }
            #expect(sends.map(\.purpose) == ["review-fetch", "review-brief", "review-overview", "review-role-regressions", "review-role-bug-hunter", "review-role-contracts", "review-role-requirements", "review-role-tests",
                                              "review-verifier"])
            #expect(sends[1].paths == ["context/diff.patch"] && sends[1].provider == "fake")

            let gaps = try #require(ReviewJSON.read([ContextGap].self, from: run.folder.appending(path: "gaps.json")))
            #expect(gaps.contains { $0.needed == "Výstup testů" && $0.reportedBy == "role-tests" })
            #expect(gaps.contains { $0.reportedBy == "gather" })
            #expect(Set(gaps.map(\.id)).count == gaps.count)
            #expect(ReviewJSON.read(ReviewRunStatus.self, from: run.folder.appending(path: "status.json"))?.stage == .planned)
            let candidates = try String(contentsOf: run.folder.appending(path: "prompts/candidates.md"), encoding: .utf8)
            #expect(candidates.contains(">    3      log(\"Auth: \\(header)\")"))
        }

        /// AKit only runs Pi: the merge request goes to Pi's model without an allowed-list entry,
        /// on a work Mac too.
        @Test func aMergeRequestGoesToPiWithoutTheAllowedList() async throws {
            let run = try await ReviewRunFixture.make(allowed: false)
            try MachineProfile(kind: .work).save(home: run.home.url)
            run.playTypicalRun()
            let result = try await ReviewPasses.run(folder: run.folder, env: run.home.env)
            #expect(result.findings.count == 2 && !run.args("brief").isEmpty)
            let claude = SendDestination(harness: .claudeCode, provider: "anthropic", account: "me", org: "corp")
            #expect(!SendPolicy.decide(origin: .mergeRequest, destination: claude, isWork: true, allowed: []).allowed, "only Pi")
        }

        /// Over the cap the review alerts, before the passes and once when the credits pass it, and goes on.
        @Test func theCapOnlyAlerts() async throws {
            let run = try await ReviewRunFixture.make(cap: 1)
            run.playTypicalRun()
            let alerts = LockedBox<[String]>([])
            let result = try await ReviewPasses.run(folder: run.folder, env: run.home.env,
                                                    options: .init(alert: { message in alerts.update { $0.append(message) } }))
            #expect(result.findings.count == 2 && !run.args("brief").isEmpty)
            #expect(alerts.value.contains { $0.hasPrefix("The estimate is ≈") && $0.contains("over the cap of 1") })
            #expect(alerts.value.filter { $0.contains("credits spent, over the cap of") }.count <= 1, "at most one alert when the credits pass it")
            #expect(ReviewJSON.read(ReviewRunStatus.self, from: run.folder.appending(path: "status.json"))?.stage != .stopped)
        }

        @Test func aFailedPassStopsTheRunAndIsLogged() async throws {
            let run = try await ReviewRunFixture.make()
            run.playTypicalRun()
            run.home.write("fake/fail-role-requirements", "")
            do {
                try await ReviewPasses.run(folder: run.folder, env: run.home.env)
                Issue.record("expected a failure")
            } catch {
                #expect(error.localizedDescription.contains("quota exceeded"))
            }
            let log = try #require(ReviewJSON.read(ReviewPassLog.self, from: run.folder.appending(path: "passes.json")))
            #expect(log.passes.map(\.name) == ["fetch", "brief", "overview", "role-regressions", "role-bug-hunter", "role-contracts", "role-requirements"])
            #expect(log.passes.last?.error?.contains("quota") == true)
            #expect(SendLog.records(env: run.home.env).last?.error?.contains("quota") == true, "a failed pass's cost still counts")
            #expect(ReviewJSON.read(ReviewRunStatus.self, from: run.folder.appending(path: "status.json"))?.stage == .failed)
        }

        @Test func invalidFindingsAreDropped() {
            #expect(ReviewCandidates.finding(["title": "x", "severity": "huge", "confidence": 0.5], role: "r", id: "f1") == nil)
            #expect(ReviewCandidates.finding(["title": "x", "severity": "high", "confidence": 1.5], role: "r", id: "f1") == nil)
            #expect(ReviewCandidates.finding(["title": " ", "severity": "high", "confidence": 0.5], role: "r", id: "f1") == nil)
            let masked = ReviewCandidates.finding(["title": "Key ghp_abcdefghijklmnopqrstuvwxyz0123456789 leaked", "severity": "high",
                                                   "confidence": 0.5, "file": "./a.swift", "line": 0], role: "r", id: "f1")
            #expect(masked?.title.contains("ghp_") == false)
            #expect(masked?.file == "a.swift" && masked?.line == nil)
        }

        @Test func secretFilesLeaveTheWorktree() async throws {
            let run = try await ReviewRunFixture.make()
            // .env was never committed; a committed key file would be removed the same way.
            #expect(!FileManager.default.fileExists(atPath: run.folder.appending(path: "worktree/.env").path))
            #expect(ReviewExtension.isBlocked("/x/config/.env.local") && ReviewExtension.isBlocked("deploy/secrets/db.txt"))
            #expect(ReviewExtension.isBlocked("certs/server.pem") && !ReviewExtension.isBlocked("src/Keys.swift"))
        }
    }
}
