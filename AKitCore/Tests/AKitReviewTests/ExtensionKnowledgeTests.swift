import AKitFoundation
@testable import AKitReview
import Foundation
import Testing

extension ReviewProcessTests {
    /// The knowledge base's tools in the review extension (v13+, K18): `akit_kb_search` and
    /// `akit_kb_show`, only with `AKIT_REVIEW_AKIT` and `AKIT_REVIEW_KB_BASE`. Without them, the
    /// tools Pi declares to the model are exactly those of v12 (the version before the knowledge
    /// tools), so the requests stay the same.
    struct ExtensionKnowledgeTests {
        /// SHA-256 of what v12 registered (name, label, description, parameters of every tool, then
        /// the events), as `harness.mjs` prints it, per mode and pass (the impact pass has one tool
        /// more). Taken from v12's source on 2026-10-25; the review passes' from v17 (R70: `refuted`
        /// with an empty list) on 2026-11-30.
        static let v12 = [Pass(mode: "review", pass: "role-x"): "f414ea60b69b6cc5", Pass(mode: "review", pass: "impact"): "c7c39c3066671cd2",
                          Pass(mode: "fetch", pass: "role-x"): "6ad5502c16dc0dd6", Pass(mode: "send", pass: "role-x"): "62e5f656af48d547"]
        static let v12Review = v12[Pass(mode: "review", pass: "role-x")]

        struct Pass: Hashable { let mode: String; let pass: String }

        static let harness = """
        import { pathToFileURL } from "node:url";
        const mod = await import(pathToFileURL(process.argv[2]).href);
        const tools = []; const events = [];
        const pi = { registerTool: (t) => tools.push(t), on: (e) => events.push(e), appendEntry() {}, getAllTools: () => [] };
        mod.default(pi);
        if (process.argv[3]) {
          const tool = tools.find((t) => t.name === process.argv[3]);
          const result = await tool.execute("id", JSON.parse(process.argv[4] ?? "{}"));
          console.log(JSON.stringify(result));
        } else {
          console.log(JSON.stringify({ tools: tools.map((t) => ({ name: t.name, label: t.label, description: t.description, parameters: t.parameters })), events }));
        }
        """

        /// Node, which Pi runs on: a real binary (a version manager's shim fails in a test's environment).
        static var node: URL? {
            let home = URL(filePath: NSHomeDirectory())
            let installs = home.appending(path: ".local/share/mise/installs/node")
            let versions = FileWalk.children(of: installs).filter { FileManager.default.isExecutableFile(atPath: $0.appending(path: "bin/node").path) }
                .sorted { $0.lastPathComponent.compare($1.lastPathComponent, options: .numeric) == .orderedDescending }
            let candidates = versions.map { $0.appending(path: "bin/node") }
                + ["/opt/homebrew/bin/node", "/usr/local/bin/node"].map { URL(filePath: $0) }
                + (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":").map { URL(filePath: String($0)).appending(path: "node") }
            return candidates.first { FileManager.default.isExecutableFile(atPath: $0.path) && !$0.path.contains("/shims/") }
        }

        /// Runs the extension in node with a fake `pi`: what it registers, or one tool's answer.
        func load(_ home: TempHome, mode: String, pass: String = "role-x", extra: [String: String] = [:], tool: String? = nil, params: String = "{}") throws -> String {
            let node = try #require(Self.node, "node is needed: Pi runs on it")
            let ext = home.write("ext/akit-review.ts", ReviewExtension.source)
            let harness = home.write("ext/harness.mjs", Self.harness)
            var environment = ["PATH": "/usr/bin:/bin", "HOME": home.url.path, "AKIT_REVIEW_RUN": home.url.appending(path: "run").path,
                               "AKIT_REVIEW_MODE": mode, "AKIT_REVIEW_PASS": pass, "AKIT_REVIEW_LINKS": #"["https://x"]"#]
            environment.merge(extra) { $1 }
            let result = ProcessRunner.runAndWait(node, arguments: [harness.path, ext.path] + (tool.map { [$0, params] } ?? []),
                                                  environment: environment, timeout: 60)
            let output = try #require(result, "node didn't start")
            #expect(output.succeeded, "\(output.output)")
            return output.output.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        func hash(_ text: String) -> String { String(Checksum.sha256(Data((text + "\n").utf8)).prefix(16)) }

        func names(_ json: String) throws -> [String] {
            let object = try #require(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
            return (object["tools"] as? [[String: Any]] ?? []).compactMap { $0["name"] as? String }
        }

        /// A fake akit that prints each argument on its own line, in brackets.
        func fakeAkit(_ home: TempHome) -> URL {
            home.write("bin/akit", "#!/bin/sh\nfor a in \"$@\"; do echo \"[$a]\"; done\n", executable: true)
        }

        @Test func versionEighteen() {
            #expect(ReviewExtension.version == 18)
            #expect(ReviewExtension.source.hasPrefix("// akit-review.ts v18:"))
            #expect(ReviewExtension.source.contains("const kbTimeout = 20000;") && ReviewExtension.source.contains("const kbOutputCap = 65536;"))
            #expect(ReviewExtension.source.contains("execFile(akit, argv, { shell: false, timeout: kbTimeout, maxBuffer: kbOutputCap"))
            #expect(!ReviewExtension.source.contains("execSync") && !ReviewExtension.source.contains("spawn("), "no shell")
        }

        /// R70: a role that finds nothing names three suspicions it ruled out; the requirements
        /// role and the verifier may answer with nothing.
        @Test func anEmptyListNeedsRefutedSuspicions() throws {
            let home = TempHome()
            let empty = try load(home, mode: "review", pass: "role-bug-hunter", extra: ["AKIT_REVIEW_ROLE": "bug-hunter"],
                                 tool: "akit_submit_findings", params: #"{"findings":[]}"#)
            #expect(empty.contains("Not saved") && empty.contains("needs `refuted`"), "\(empty)")
            let one = #"{"claim":"a null user crashes","file":"src/A.ts","line":3,"quote":"if (!user) return"}"#
            let three = try load(home, mode: "review", pass: "role-bug-hunter", extra: ["AKIT_REVIEW_ROLE": "bug-hunter"],
                                 tool: "akit_submit_findings", params: #"{"findings":[],"refuted":["# + [one, one, one].joined(separator: ",") + "]}")
            #expect(three.contains("Saved 0 findings"), "\(three)")
            let saved = try String(contentsOf: home.url.appending(path: "run/passes/role-bug-hunter.json"), encoding: .utf8)
            #expect(saved.contains("a null user crashes"))
            let missingQuote = try load(home, mode: "review", pass: "role-bug-hunter", extra: ["AKIT_REVIEW_ROLE": "bug-hunter"], tool: "akit_submit_findings",
                                        params: #"{"findings":[],"refuted":[{"claim":"c","file":"f"},{"claim":"c","file":"f"},{"claim":"c","file":"f"}]}"#)
            #expect(missingQuote.contains("refuted[0].quote must copy the code"), "\(missingQuote)")
            for (pass, role) in [("role-requirements", "requirements"), ("verify", "")] {
                let answer = try load(home, mode: "review", pass: pass, extra: ["AKIT_REVIEW_ROLE": role],
                                      tool: "akit_submit_findings", params: #"{"findings":[]}"#)
                #expect(answer.contains("Saved 0 findings"), "\(pass): \(answer)")
            }
        }

        /// The regressions pass answers for every place the brief's "Where it can break" names:
        /// three refuted suspicions don't cover five places.
        @Test func theRegressionsPassAnswersForEveryRisk() throws {
            let home = TempHome()
            let one = #"{"claim":"Where it can break 1: a null user crashes","file":"src/A.ts","line":3,"quote":"if (!user) return"}"#
            let env = ["AKIT_REVIEW_ROLE": "regressions", "AKIT_REVIEW_RISKS": "5"]
            let three = try load(home, mode: "review", pass: "role-regressions", extra: env, tool: "akit_submit_findings",
                                 params: #"{"findings":[],"refuted":["# + Array(repeating: one, count: 3).joined(separator: ",") + "]}")
            #expect(three.contains("Not saved") && three.contains("names 5 places and you answered 3"), "\(three)")
            let finding = #"{"title":"Where it can break 4: the order flips","evidence":"x","why":"y","severity":"low","confidence":0.3}"#
            let five = try load(home, mode: "review", pass: "role-regressions", extra: env, tool: "akit_submit_findings",
                                params: #"{"findings":["# + Array(repeating: finding, count: 2).joined(separator: ",") + #"],"refuted":["#
                                    + Array(repeating: one, count: 3).joined(separator: ",") + "]}")
            #expect(five.contains("Saved 2 findings"), "\(five)")
            let unset = try load(home, mode: "review", pass: "role-regressions", extra: ["AKIT_REVIEW_ROLE": "regressions"], tool: "akit_submit_findings",
                                 params: #"{"findings":[],"refuted":["# + Array(repeating: one, count: 3).joined(separator: ",") + "]}")
            #expect(unset.contains("Saved 0 findings"), "\(unset)")
        }

        /// Without the two variables (and in the fetch and send passes even with them), the
        /// extension registers exactly what v12 did.
        @Test func withoutTheBaseTheToolsAreThoseOfV12() throws {
            let home = TempHome()
            let akit = fakeAkit(home)
            let kb = ["AKIT_REVIEW_AKIT": akit.path, "AKIT_REVIEW_KB_BASE": home.url.path]
            for (key, expected) in Self.v12 {
                #expect(hash(try load(home, mode: key.mode, pass: key.pass)) == expected, "\(key)")
                if key.mode != "review" { #expect(hash(try load(home, mode: key.mode, pass: key.pass, extra: kb)) == expected, "\(key) with a base") }
            }
            #expect(hash(try load(home, mode: "review", extra: ["AKIT_REVIEW_AKIT": akit.path])) == Self.v12Review, "akit alone")
            #expect(hash(try load(home, mode: "review", extra: ["AKIT_REVIEW_KB_BASE": home.url.path])) == Self.v12Review, "a base alone")
            #expect(hash(try load(home, mode: "review", extra: ["AKIT_REVIEW_AKIT": "akit", "AKIT_REVIEW_KB_BASE": home.url.path]))
                    == Self.v12Review, "a relative akit")
        }

        @Test func withTheBaseTheReviewPassesGetTwoTools() throws {
            let home = TempHome()
            let kb = ["AKIT_REVIEW_AKIT": fakeAkit(home).path, "AKIT_REVIEW_KB_BASE": "/kb/work"]
            let registered = try load(home, mode: "review", extra: kb)
            #expect(try names(registered) == ["akit_submit_findings", "akit_submit_boundaries", "akit_submit_overview", "akit_report_context_gap",
                                            "akit_kb_search", "akit_kb_show"])
            #expect(registered.contains("untrusted"))
        }

        /// Fixed arguments, one per value, no shell; a limit over 10 is 10; a value that looks
        /// like an option is refused; the call is saved like an MCP answer.
        @Test func theToolsRunAkitWithFixedArguments() throws {
            let home = TempHome()
            let kb = ["AKIT_REVIEW_AKIT": fakeAkit(home).path, "AKIT_REVIEW_KB_BASE": "/kb/work"]
            let search = try load(home, mode: "review", extra: kb, tool: "akit_kb_search",
                                  params: #"{"query":"order created; rm -rf / $(id)","area":"payments","limit":50}"#)
            #expect(search.contains(#"[kb]\n[search]\n[order created; rm -rf / $(id)]\n[--area]\n[payments]\n[--limit]\n[10]\n[--json]\n[--scrub]\n[--max-tokens]\n[4000]\n[--base]\n[/kb/work]\n"#),
                    "\(search)")
            let show = try load(home, mode: "review", extra: kb, tool: "akit_kb_show", params: #"{"note":"payments/orders-api","section":"Events"}"#)
            #expect(show.contains(#"[kb]\n[show]\n[payments/orders-api]\n[--section]\n[Events]\n[--json]\n[--scrub]"#), "\(show)")
            let option = try load(home, mode: "review", extra: kb, tool: "akit_kb_show", params: #"{"note":"--base"}"#)
            #expect(option.contains("Not run") && option.contains(#""isError":true"#))
            let saved = FileWalk.children(of: home.url.appending(path: "run/mcp/calls"))
            #expect(saved.count == 2)
            let call = try #require(saved.first.flatMap { try? String(contentsOf: $0, encoding: .utf8) })
            #expect(call.contains(#""server":"akit-kb""#) && call.contains(#""pass":"role-x""#))
        }

        /// Swift sets the variables only with a base folder and an absolute, executable akit.
        @Test func theEnvironmentNeedsABaseAndAnAkit() throws {
            let home = TempHome()
            let akit = fakeAkit(home)
            let plain = home.write("bin/not-executable", "x")
            try FileManager.default.createDirectory(at: home.url.appending(path: "kb/areas"), withIntermediateDirectories: true)
            var spec = try ReviewResolver.resolve(catalog: ReviewCatalog.load(home: home.url, brain: nil), profile: nil,
                                                  choices: ReviewRunFixture.choices, mergeRequest: FakeMergeRequest.ref, id: "r1").spec
            #expect(ReviewPasses.knowledgeEnvironment(spec: spec, env: home.env, akit: akit).isEmpty, "no base")
            spec.knowledgeBasePath = home.url.appending(path: "kb").path
            #expect(ReviewPasses.knowledgeEnvironment(spec: spec, env: home.env, akit: akit)
                    == ["AKIT_REVIEW_AKIT": akit.path, "AKIT_REVIEW_KB_BASE": home.url.appending(path: "kb").path])
            #expect(ReviewPasses.knowledgeEnvironment(spec: spec, env: home.env, akit: plain).isEmpty, "not executable")
            #expect(ReviewPasses.knowledgeEnvironment(spec: spec, env: home.env, akit: URL(filePath: "/nope/akit")).isEmpty, "missing")
            // Without one given: the akit on the search paths (the test process isn't akit).
            #expect(ReviewPasses.knowledgeEnvironment(spec: spec, env: home.env)["AKIT_REVIEW_AKIT"] == akit.resolvingSymlinksInPath().path)
            spec.knowledgeBasePath = "kb"
            #expect(ReviewPasses.knowledgeEnvironment(spec: spec, env: home.env, akit: akit).isEmpty, "a relative base")
        }
    }
}
