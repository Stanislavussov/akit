import AKitFoundation
@testable import AKitReview
import Foundation
import Testing

struct ConfigEditorTests {
    /// AF12: the global roles are the `review-*` skills of `~/.agents/skills`; the scenarios, the
    /// defaults and `removed:` are in `~/.akit/local/review`. A brain is not read.
    @Test func theGlobalLevelIsAgentsSkillsAndLocalReview() throws {
        let home = TempHome()
        let role = try #require(ReviewBuiltIns.roleFiles["security"]).replacingOccurrences(of: "max_findings: 6", with: "max_findings: 2")
        home.write(".agents/skills/review-security/SKILL.md", role)
        home.write(".agents/skills/review-own/SKILL.md", ReviewTemplates.role("own"))
        // A user's other skill there is not a role, and no problem either.
        home.write(".agents/skills/tdd/SKILL.md", "---\nname: tdd\ndescription: Test first.\n---\n")
        // Nor is a review-* skill without an akit-review: block (one from skills.sh, say).
        home.write(".agents/skills/review-pr/SKILL.md", "---\nname: review-pr\ndescription: Review a pull request.\n---\nSteps.\n")
        home.write(".akit/local/review/scenarios/infra.yaml", "id: infra\ntitle: Infra\nroles: { required: [own] }\n")
        home.write(".akit/local/review/review.yaml", "summary_language: de\nremoved:\n  roles: [tests]\n  scenarios: [feature]\n")
        // A brain's old layer is just a folder now: nothing of it is read.
        home.write("brain/layers/review/skills/review-old/SKILL.md", ReviewTemplates.role("old"))
        home.write("brain/layers/review/scenarios/old.yaml", "id: old\ntitle: Old\nroles: { required: [old] }\n")

        let catalog = ReviewCatalog.load(home: home.url)
        #expect(catalog.problems.isEmpty, "\(catalog.problems)")
        #expect(catalog.roles.first { $0.id == "security" }?.source == .global)
        #expect(catalog.roles.first { $0.id == "security" }?.maxFindings == 2)
        #expect(catalog.roles.first { $0.id == "own" }?.source == .global)
        #expect(!catalog.roles.contains { $0.id == "tdd" || $0.id == "old" || $0.id == "pr" })
        #expect(catalog.scenarios.first { $0.id == "infra" }?.source == .global)
        #expect(!catalog.scenarios.contains { $0.id == "old" })
        #expect(catalog.globalDefaults.summaryLanguage == .german)
        #expect(catalog.removedRoles == ["tests"] && catalog.removedScenarios == ["feature"])
        #expect(!catalog.roles.contains { $0.id == "tests" } && !catalog.scenarios.contains { $0.id == "feature" })
        // What a role or a scenario can link: only the skills of ~/.agents/skills, not the roles.
        #expect(catalog.skills.map(\.name) == ["tdd"])
        #expect(ReviewRoleWriter.skills(home: home.url).map(\.place) == ["built-in", "agents"])

        #expect(ReviewConfigEditor.file(.role, id: "own", level: .global, home: home.url).path
                .hasSuffix("/.agents/skills/review-own/SKILL.md"))
        #expect(ReviewConfigEditor.file(.scenario, id: "infra", level: .global, home: home.url).path
                .hasSuffix("/.akit/local/review/scenarios/infra.yaml"))
        #expect(ReviewConfigEditor.file(.defaults, id: "", level: .global, home: home.url).path.hasSuffix("/.akit/local/review/review.yaml"))
    }

    /// A new role from the template is Manual in the harnesses; a run's copy of it is not, so a
    /// pass that loads it with `--skill` still sees it.
    @Test func aNewRoleIsManualButItsRunCopyIsNot() throws {
        let text = ReviewTemplates.role("own")
        #expect(text.contains("\ndisable-model-invocation: true\n"))
        let role = try ReviewRole.parse(text, source: .global)
        #expect(!role.runText.contains("disable-model-invocation"))
        #expect(role.runText == text.replacingOccurrences(of: "disable-model-invocation: true\n", with: ""))
        #expect(try ReviewRole.parse(role.runText, source: .global).maxFindings == role.maxFindings)
        // A role without the line, or without frontmatter at all, keeps its text.
        let builtIn = try ReviewRole.parse(try #require(ReviewBuiltIns.roleFiles["security"]), source: .builtIn)
        #expect(builtIn.runText == builtIn.text)
        // The line in the body is the role's own text.
        let body = text + "disable-model-invocation: is a frontmatter key\n"
        #expect(try ReviewRole.parse(body, source: .global).runText.hasSuffix("disable-model-invocation: is a frontmatter key\n"))
    }

    /// Runs saved before AF12 name the global level "brain".
    @Test func anOldRunsBrainSourceReadsAsGlobal() throws {
        let decoded = try JSONDecoder().decode(Sourced<Int>.self, from: Data(#"{"value":3,"source":"brain"}"#.utf8))
        #expect(decoded.source == .global && decoded.value == 3)
        let encoded = String(decoding: try JSONEncoder().encode(Sourced(3, .global)), as: UTF8.self)
        #expect(encoded.contains(#""source":"global""#))
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(Sourced<Int>.self, from: Data(#"{"value":3,"source":"layer"}"#.utf8)) }
    }

    @Test func editsShowADiffAndAreWritten() throws {
        let home = TempHome()
        let old = try #require(ReviewBuiltIns.roleFiles["security"])
        home.write(".agents/skills/review-security/SKILL.md", old)
        let new = old.replacingOccurrences(of: "max_findings: 6", with: "max_findings: 2")
        let save = try ReviewConfigEditor.plan(.role, id: "security", text: new, level: .global, home: home.url)
        #expect(save.diff.contains("-   max_findings: 6") && save.diff.contains("+   max_findings: 2"))
        #expect(save.file.path.hasSuffix("/.agents/skills/review-security/SKILL.md"))
        try ReviewConfigEditor.apply(save)
        #expect(try String(contentsOf: save.file, encoding: .utf8) == new)
        #expect(ReviewCatalog.load(home: home.url).roles.first { $0.id == "security" }?.maxFindings == 2)

        #expect(throws: ReviewRole.Failure.self) {
            try ReviewConfigEditor.plan(.role, id: "security", text: "---\nname: review-security\nakit-review:\n  max_findings: 99\n---\n",
                                        level: .global, home: home.url)
        }
        #expect(throws: ReviewConfigEditor.Failure.self) {
            try ReviewConfigEditor.plan(.role, id: "tests", text: new, level: .global, home: home.url)
        }
    }

    @Test func projectCopiesAndResetToGlobal() throws {
        let home = TempHome()
        home.write(".akit/local/review/projects/orders.yaml", "gitlab: { host: https://gitlab.corp.example, project_path: team/orders-service }\n")
        let catalog = ReviewCatalog.load(home: home.url)
        var save = try ReviewConfigEditor.duplicate(.role, id: "tests", toProject: "orders", catalog: catalog, home: home.url)
        save.new = save.new.replacingOccurrences(of: "max_findings: 6", with: "max_findings: 1")
        try ReviewConfigEditor.apply(save)
        let profile = try #require(ReviewCatalog.load(home: home.url).profiles.first)
        let roles = ReviewCatalog.load(home: home.url).roles(for: profile)
        #expect(roles.first { $0.id == "tests" }?.source == .project)
        #expect(roles.first { $0.id == "tests" }?.maxFindings == 1)

        var trashed: [URL] = []
        try ReviewConfigEditor.resetToGlobal(.role, id: "tests", project: "orders", home: home.url, trash: { url in
            trashed.append(url)
            try FileManager.default.removeItem(at: url)
            return nil
        })
        #expect(trashed.first?.lastPathComponent == "review-tests")
        #expect(ReviewCatalog.load(home: home.url).roles(for: profile).first { $0.id == "tests" }?.source == .builtIn)
    }

    @Test func impactAndSummaryLanguageAtEachLevel() throws {
        let home = TempHome()
        // A profile's flow `review:` block: set, change, take out.
        let profile = "gitlab: { host: https://g, project_path: a/b }\nreview: { max_inline: 5 }   # keep\n"
        let file = home.write(".akit/local/review/projects/app.yaml", profile)
        let set = try ReviewConfigEditor.reviewSetting(impact: .off, profile: "app", home: home.url)
        #expect(set.new == "gitlab: { host: https://g, project_path: a/b }\nreview: { max_inline: 5, impact: off }   # keep\n")
        #expect(try String(contentsOf: file, encoding: .utf8) == profile, "nothing written before the save")
        home.write(".akit/local/review/projects/app.yaml", set.new)
        let changed = try ReviewConfigEditor.reviewSetting(impact: .always, profile: "app", home: home.url)
        #expect(changed.new.contains("review: { max_inline: 5, impact: always }"))
        let out = try ReviewConfigEditor.reviewSetting(impact: nil, profile: "app", home: home.url)
        #expect(out.new == profile)
        // A block `review:` and a profile without one.
        home.write(".akit/local/review/projects/block.yaml", "gitlab: { host: https://g, project_path: a/b }\nreview:\n  max_inline: 5\n")
        let language = try ReviewConfigEditor.reviewSetting(summaryLanguage: .russian, profile: "block", home: home.url)
        #expect(language.new == "gitlab: { host: https://g, project_path: a/b }\nreview:\n  summary_language: ru\n  max_inline: 5\n")
        home.write(".akit/local/review/projects/bare.yaml", "gitlab: { host: https://g, project_path: a/b }\n")
        #expect(try ReviewConfigEditor.reviewSetting(summaryLanguage: .czech, profile: "bare", home: home.url).new
                .hasSuffix("review:\n  summary_language: cs\n"))
        #expect(throws: ReviewConfigEditor.Failure.self) {
            try ReviewConfigEditor.reviewSetting(impact: .off, profile: "missing", home: home.url)
        }
        // The global review.yaml: a commented-out line becomes the setting, a set one changes, nil takes it out.
        home.write(".akit/local/review/review.yaml", "impact: auto        # look elsewhere\n# summary_language: en  # the overview's language\n")
        let globalLanguage = try ReviewConfigEditor.reviewSetting(summaryLanguage: .german, profile: nil, home: home.url)
        #expect(globalLanguage.new == "impact: auto        # look elsewhere\nsummary_language: de  # the overview's language\n")
        #expect(globalLanguage.level == .global && globalLanguage.kind == .defaults)
        #expect(globalLanguage.file.path.hasSuffix("/.akit/local/review/review.yaml"))
        let globalImpact = try ReviewConfigEditor.reviewSetting(impact: nil, profile: nil, home: home.url)
        #expect(globalImpact.new == "# summary_language: en  # the overview's language\n")
    }

    /// R69: the harness per level, and Claude Code's models in the global `claude:` block.
    @Test func harnessAndClaudeModels() throws {
        let home = TempHome()
        home.write(".akit/local/review/projects/app.yaml", "gitlab: { host: https://g, project_path: a/b }\nreview: { max_inline: 5 }\n")
        let project = try ReviewConfigEditor.reviewSetting(harness: .claudeCode, profile: "app", home: home.url)
        #expect(project.new.contains("review: { max_inline: 5, harness: claude-code }"))
        // A global review.yaml copied from the defaults: the block becomes one line.
        home.write(".akit/local/review/review.yaml", ReviewBuiltIns.defaultsYAML)
        let globalHarness = try ReviewConfigEditor.reviewSetting(harness: .claudeCode, profile: nil, home: home.url)
        #expect(globalHarness.new.contains("\nharness: claude-code         # who runs the passes"))
        let models = try ReviewConfigEditor.claudeSettings(passes: ReviewModelChoice(model: "haiku", thinking: "medium"),
                                                           verifier: ReviewModelChoice(model: "opus", thinking: ""), github: true,
                                                           home: home.url)
        #expect(models.new.contains("claude: { models: { passes: \"haiku\", verifier: \"opus\" }, thinking: { passes: \"medium\" }, github: true }"))
        #expect(!models.new.contains("    passes: sonnet"), "the old block is gone")
        let parsed = try ReviewSettingsPatch.parse(ReviewYAML.map(models.new), where: "review.yaml")
        #expect(parsed.claudePasses == ReviewModelChoice(model: "haiku", thinking: "medium") && parsed.claudeVerifier == ReviewModelChoice(model: "opus"))
        #expect(parsed.claudeGitHub == true)
        #expect(parsed.passes == (try ReviewSettingsPatch.parse(ReviewYAML.map(ReviewBuiltIns.defaultsYAML), where: "x")).passes, "Pi's models stay")
        let cleared = try ReviewConfigEditor.claudeSettings(passes: ReviewModelChoice(model: ""), verifier: ReviewModelChoice(model: ""), github: false,
                                                            home: home.url)
        #expect(!cleared.new.contains("claude:"))
    }
}
