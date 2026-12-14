import AKitFoundation
import AKitReview
import Foundation
import Testing
@testable import AKitCommandLine

/// `akit review roles|role|scenario|defaults|profile`: new roles and configuration from the
/// terminal; Review → Roles and Scenarios in the app only shows them.
extension AKitCLITests {
    /// `akit review …` with stdin text and a fake Trash.
    func reviewConfig(_ arguments: [String], stdin: String = "") async -> (code: Int32, out: String, err: String) {
        var out: [String] = [], err: [String] = []
        let code = await AKitCLI.run(["review"] + arguments, env: env, cwd: home,
                                     out: { out.append($0) }, err: { err.append($0) },
                                     trash: { url in
                                         let target = home.appending(path: "Trash/\(UUID().uuidString)")
                                         try fm.createDirectory(at: target, withIntermediateDirectories: true)
                                         try fm.moveItem(at: url, to: target.appending(path: url.lastPathComponent))
                                         return target
                                     }, input: { Data(stdin.utf8) })
        return (code, out.joined(separator: "\n"), err.joined(separator: "\n"))
    }

    @Test func reviewRoleNewShowsDiffThenWritesWithYes() async throws {
        let roleFile = home.appending(path: ".agents/skills/review-performance/SKILL.md")
        let listed = await reviewConfig(["roles"])
        #expect(listed.code == 0 && listed.out.contains("bug-hunter  [built-in]"), "\(listed)")

        let dry = await reviewConfig(["role", "new", "performance"])
        #expect(dry.code == 0, "\(dry)")
        #expect(dry.out.contains("New role performance in Global: \(roleFile.path)") && dry.out.contains("+ name: review-performance"))
        #expect(dry.out.contains("Nothing written"))
        #expect(!fm.fileExists(atPath: roleFile.path))

        let saved = await reviewConfig(["role", "new", "review-performance", "--yes"])
        #expect(saved.code == 0 && saved.out.contains("Saved."), "\(saved)")
        // A global role is a skill the harnesses see: Manual, so they don't list it in every request.
        #expect(try String(contentsOf: roleFile, encoding: .utf8).contains("\ndisable-model-invocation: true\n"))
        #expect(await reviewConfig(["roles"]).out.contains("performance  [global]"))
        #expect(await reviewConfig(["role", "new", "performance"]).err.contains("already has role performance"))
        #expect(await reviewConfig(["role", "show", "performance"]).out.contains("name: review-performance"))

        // An agent's own text from stdin; a broken one is refused before anything is written.
        let text = ReviewTemplates.role("performance").replacingOccurrences(of: "max_findings: 6", with: "max_findings: 2")
        let edited = await reviewConfig(["role", "save", "performance", "--file", "-", "--yes"], stdin: text)
        #expect(edited.code == 0 && edited.out.contains("-   max_findings: 6") && edited.out.contains("+   max_findings: 2"), "\(edited)")
        #expect(ReviewCatalog.load(home: home).roles.first { $0.id == "performance" }?.maxFindings == 2)
        let broken = await reviewConfig(["role", "save", "performance", "--file", "-"], stdin: "---\nname: other\n---\n")
        #expect(broken.code != 0 && !broken.err.isEmpty, "\(broken)")
        let wrongName = await reviewConfig(["role", "save", "performance", "--file", "-"],
                                           stdin: ReviewTemplates.role("speed"))
        #expect(wrongName.err.contains("The name must be review-performance."), "\(wrongName)")
    }

    @Test func reviewProjectCopiesAndScenarios() async throws {
        let profile = await reviewConfig(["profile", "new", "orders", "--yes"])
        #expect(profile.code == 0, "\(profile)")
        #expect(await reviewConfig(["profile", "show", "orders"]).out.contains("project: orders"))

        let copy = await reviewConfig(["role", "duplicate", "tests", "--project", "orders", "--yes"])
        #expect(copy.code == 0 && copy.out.contains("in Project orders"), "\(copy)")
        let json = await reviewConfig(["roles", "--project", "orders", "--json"])
        #expect(json.out.contains("\"id\" : \"tests\"") && json.out.contains("\"source\" : \"project\""), "\(json)")
        #expect(await reviewConfig(["role", "duplicate", "tests", "--project", "orders"]).err.contains("already has its own"))

        let folder = home.appending(path: ".akit/local/review/projects/orders/skills/review-tests")
        let dry = await reviewConfig(["role", "reset", "tests", "--project", "orders"])
        #expect(dry.out.contains("Would move") && fm.fileExists(atPath: folder.path), "\(dry)")
        let reset = await reviewConfig(["role", "reset", "tests", "--project", "orders", "--yes"])
        #expect(reset.code == 0 && !fm.fileExists(atPath: folder.path), "\(reset)")
        #expect(fm.fileExists(atPath: home.appending(path: "Trash").path))

        let scenario = await reviewConfig(["scenario", "new", "hotfix", "--project", "orders", "--yes"])
        #expect(scenario.code == 0, "\(scenario)")
        #expect(await reviewConfig(["scenarios", "--project", "orders"]).out.contains("hotfix  [project]"))
        #expect(!(await reviewConfig(["scenarios"]).out.contains("hotfix")))
        #expect(await reviewConfig(["role", "new", "x", "--project", "nope"]).err.contains("no project profile nope"))
        #expect(await reviewConfig(["defaults", "show"]).out.contains("models:"))
        #expect(await reviewConfig(["defaults", "show", "--project", "orders"]).err.contains("profile's review: block"))
        #expect(await reviewConfig(["--help"]).out.contains("akit review role new ID"))

        // Ids name files: no way out of the review folders, no run flags dropped quietly.
        let escape = await reviewConfig(["scenario", "reset", "../../orders", "--project", "orders", "--yes"])
        #expect(escape.code != 0 && escape.err.contains("not a scenario id"), "\(escape)")
        #expect(fm.fileExists(atPath: home.appending(path: ".akit/local/review/projects/orders.yaml").path))
        #expect(await reviewConfig(["profile", "show", "../../../x"]).err.contains("not a profile id"))
        #expect(await reviewConfig(["role", "new", "perf", "--scenario", "hotfix"]).err.contains("takes only --project"))
        #expect(await reviewConfig(["profile", "show", "nope"]).err.contains("akit review profile new nope"))
        let onlyHere = await reviewConfig(["scenario", "reset", "hotfix", "--project", "orders"])
        #expect(onlyHere.out.contains("orders has no scenario hotfix any more"), "\(onlyHere)")
        #expect(await reviewConfig(["role", "new", "security"]).out.contains("built into AKit"))

        // Write with AI…: the skills to pick, and the flags it needs.
        try write(".agents/skills/house-style/SKILL.md", "---\nname: house-style\ndescription: Our rules\n---\n")
        let skills = await reviewConfig(["role", "skills"])
        #expect(skills.out.contains("review-role-writer  [built-in]") && skills.out.contains("house-style  [agents]"), "\(skills)")
        #expect(await reviewConfig(["role", "skills", "--json"]).out.contains("\"place\" : \"agents\""))
        #expect(await reviewConfig(["role", "write", "i18n"]).err.contains("--describe TEXT"))
        #expect(await reviewConfig(["role", "write", "i18n", "--describe", "x", "--skill", "nope"]).err.contains("There is no skill nope"))
        #expect(await reviewConfig(["role", "new", "i18n", "--describe", "x"]).err.contains("go with akit review role write"))
        #expect(await reviewConfig(["defaults", "write", "--describe", "y"]).err.contains("Only a role or a scenario"))
    }

    @Test func reviewLinksSkillsAndDeletesScenarios() async throws {
        try write(".agents/skills/house-style/SKILL.md", "---\nname: house-style\ndescription: Our rules\n---\nRules.\n")
        #expect(await reviewConfig(["scenario", "skills"]).out.contains("review-scenario-writer  [built-in]"))
        let linked = await reviewConfig(["role", "link", "security", "house-style", "--yes"])
        #expect(linked.code == 0 && linked.out.contains("+   skills: [house-style]"), "\(linked)")
        #expect(ReviewCatalog.load(home: home).roles.first { $0.id == "security" }?.skills == ["house-style"])
        let unknown = await reviewConfig(["scenario", "link", "bugfix", "nope"])
        #expect(unknown.code == 0 && unknown.err.contains("no skill on this Mac is called nope"), "\(unknown)")
        let unlinked = await reviewConfig(["role", "unlink", "security", "house-style", "--yes"])
        #expect(unlinked.code == 0 && ReviewCatalog.load(home: home).roles.first { $0.id == "security" }?.skills == [])

        let dry = await reviewConfig(["scenario", "delete", "dependency-upgrade"])
        #expect(dry.code == 0 && dry.out.contains("Roles only this scenario uses, deleted too: upgrade-risk."), "\(dry)")
        #expect(dry.out.contains("Nothing changed"))
        let kept = await reviewConfig(["scenario", "delete", "dependency-upgrade", "--keep-roles", "--yes"])
        #expect(kept.code == 0 && kept.out.contains("Deleted."), "\(kept)")
        let catalog = ReviewCatalog.load(home: home)
        #expect(!catalog.scenarios.contains { $0.id == "dependency-upgrade" } && catalog.roles.contains { $0.id == "upgrade-risk" })
        let role = await reviewConfig(["role", "delete", "upgrade-risk", "--yes"])
        #expect(role.code == 0 && !ReviewCatalog.load(home: home).roles.contains { $0.id == "upgrade-risk" }, "\(role)")
        #expect(await reviewConfig(["role", "delete", "upgrade-risk"]).err.contains("There is no role upgrade-risk"))
        #expect(await reviewConfig(["role", "delete", "tests", "--keep-roles"]).err.contains("--keep-roles goes with"))
    }
}
