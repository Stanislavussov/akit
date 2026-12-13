import Foundation
import Testing
import AKitBrain
import AKitFoundation
@testable import AKitCommandLine

/// `akit import skills`, `akit layer new` and `akit layer skill add`, run in-process against a
/// temporary fake home with a git brain and skills in `~/.agents/skills`.
struct LayerCLITests {
    let home: URL
    let fm = FileManager.default

    init() throws {
        home = fm.temporaryDirectory.appending(path: "akit-cli-layer-\(UUID().uuidString)")
        try fm.createDirectory(at: home, withIntermediateDirectories: true)
    }

    var env: HarnessEnvironment {
        HarnessEnvironment(homeDirectory: home, variables: [
            "HOME": home.path, "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_AUTHOR_NAME": "Test", "GIT_AUTHOR_EMAIL": "test@example.com",
            "GIT_COMMITTER_NAME": "Test", "GIT_COMMITTER_EMAIL": "test@example.com",
        ], executableSearchPaths: [URL(filePath: "/usr/bin")])
    }

    var brain: URL { Brain.defaultRoot(home: home) }

    func write(_ path: String, _ text: String) throws {
        let url = home.appending(path: path)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func read(_ path: String) throws -> String { try String(contentsOf: home.appending(path: path), encoding: .utf8) }

    func akit(_ arguments: String...) async -> (code: Int32, out: String, err: String) {
        var out: [String] = [], err: [String] = []
        let code = await AKitCLI.run(arguments, env: env, cwd: home, projectsRoot: home.appending(path: "Projects"), hostName: "TestMac.local",
                                     installedTargets: ["claude", "pi"], out: { out.append($0) }, err: { err.append($0) },
                                     hardwareHash: { "test-hardware" })
        return (code, out.joined(separator: "\n"), err.joined(separator: "\n"))
    }

    func lastCommit() async throws -> String {
        let result = try #require(await ProcessRunner.run(URL(filePath: "/usr/bin/git"), arguments: ["log", "-1", "--format=%s"], directory: brain,
                                                           environment: env.variables, timeout: 20))
        return result.output.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func setUp() async throws {
        try await BrainSetup.create(at: brain, env: env)
        try write(".agents/skills/deploy/SKILL.md", "---\nname: deploy\ndescription: Deploys the app\n---\n")
        try write(".agents/skills/notes/SKILL.md", "---\nname: notes\ndescription: Takes notes\n---\n")
    }

    @Test func importListsThenShowsThenCopiesWithYes() async throws {
        try await setUp()
        let listed = await akit("import", "skills")
        #expect(listed.code == 0, "\(listed.err)")
        #expect(listed.out.contains("Import from ~/.agents/skills into the core layer (manual) of ~/.akit/registry:"), "\(listed.out)")
        #expect(listed.out.contains("  [ ] deploy: copy"), "\(listed.out)")
        #expect(listed.out.hasSuffix("Name the skills to import (akit import skills NAME…), or --all."), "\(listed.out)")

        let shown = await akit("import", "skills", "deploy")
        #expect(shown.out.contains("  [x] deploy: copy"), "\(shown.out)")
        #expect(shown.out.contains("  [ ] notes: copy"), "\(shown.out)")
        #expect(shown.out.contains("+   - name: deploy"), "\(shown.out)")
        #expect(shown.out.hasSuffix("Run again with --yes to import them."))
        #expect(!fm.fileExists(atPath: brain.appending(path: "skills/deploy").path), "the preview only reads")

        let json = await akit("import", "skills", "deploy", "--json")
        let shownJSON = try JSONDecoder().decode(ImportJSON.self, from: Data(json.out.utf8))
        #expect(shownJSON.chosen == ["deploy"])
        #expect(shownJSON.candidates.map(\.name) == ["deploy", "notes"])
        #expect(shownJSON.copied == nil)

        let done = await akit("import", "skills", "deploy", "--yes")
        #expect(done.code == 0, "\(done.err)")
        #expect(done.out.hasSuffix("Imported 1 skill into the core layer, committed. akit plan shows what akit apply would change."))
        #expect(try read(".akit/registry/skills/deploy/SKILL.md").contains("Deploys the app"))
        #expect(try read(".akit/registry/layers/core/layer.yaml").contains("- name: deploy\n    mode: manual"))
        #expect(try await lastCommit() == "Import 1 skill into the core layer")
        #expect(fm.fileExists(atPath: home.appending(path: ".agents/skills/deploy/SKILL.md").path), "the original stays")

        let again = await akit("import", "skills", "deploy", "--yes")
        #expect(again.code == 0)
        #expect(again.out.contains("   -  deploy: already imported"), "\(again.out)")
        #expect(again.out.hasSuffix("Nothing to import."))
    }

    @Test func importRefusesWhatItCantDo() async throws {
        try await setUp()
        let unknown = await akit("import", "skills", "nope")
        #expect(unknown.code != 0)
        #expect(unknown.err.contains("No skill nope in ~/.agents/skills."), "\(unknown.err)")

        let noLayer = await akit("import", "skills", "deploy", "--layer", "work")
        #expect(noLayer.err.contains("No layer named work. akit layers lists them; akit layer new work makes it."), "\(noLayer.err)")

        let unnamed = await akit("import", "skills", "--yes")
        #expect(unnamed.code != 0)
        #expect(unnamed.err.contains("Name the skills to import"), "\(unnamed.err)")

        try write(".akit/registry/skills/deploy/SKILL.md", "---\nname: deploy\ndescription: Another deploy\n---\n")
        let different = await akit("import", "skills", "deploy", "--yes")
        #expect(different.code != 0)
        #expect(different.err.contains("The brain has a different skills/deploy."), "\(different.err)")
        #expect(try read(".akit/registry/skills/deploy/SKILL.md").contains("Another deploy"), "left alone")
    }

    @Test func aNewLayerThenItsSkills() async throws {
        try await setUp()
        let shown = await akit("layer", "new", "work", "--requires", "core", "--description", "Work skills")
        #expect(shown.code == 0, "\(shown.err)")
        #expect(shown.out.contains("Create layers/work/layer.yaml in ~/.akit/registry, committed:\n  + name: work\n  + description: Work skills\n  + requires: [core]"),
                "\(shown.out)")
        #expect(!fm.fileExists(atPath: brain.appending(path: "layers/work").path), "the preview only reads")

        let created = await akit("layer", "new", "work", "--requires", "core", "--description", "Work skills", "--yes")
        #expect(created.code == 0, "\(created.err)")
        #expect(try read(".akit/registry/layers/work/layer.yaml") == "name: work\ndescription: Work skills\nrequires: [core]\n")
        #expect(try await lastCommit().contains("work"))

        let twice = await akit("layer", "new", "work")
        #expect(twice.err.contains("A layer named work already exists."), "\(twice.err)")

        let added = await akit("layer", "skill", "add", "work", "akit-context", "--mode", "manual")
        #expect(added.out.contains("layers/work/layer.yaml, committed:"), "\(added.out)")
        #expect(added.out.contains("+ skills:\n  +   - name: akit-context\n  +     mode: manual"), "\(added.out)")
        #expect(added.out.hasSuffix("Run again with --yes to add it."))

        let written = await akit("layer", "skill", "add", "work", "akit-context", "--mode", "manual", "--yes")
        #expect(written.code == 0, "\(written.err)")
        #expect(try read(".akit/registry/layers/work/layer.yaml").contains("- name: akit-context\n    mode: manual"))
        #expect(try await lastCommit() == "Add akit-context to layer work")
    }

    @Test func layerRefusesWhatItCantDo() async throws {
        try await setUp()
        let notInBrain = await akit("layer", "skill", "add", "core", "deploy", "--mode", "auto")
        #expect(notInBrain.err.contains("Not in the brain's skills/: deploy. akit import skills copies them in."), "\(notInBrain.err)")

        let noMode = await akit("layer", "skill", "add", "core", "akit")
        #expect(noMode.err.contains("Give the mode: --mode auto or --mode manual."), "\(noMode.err)")

        let listed = await akit("layer", "skill", "add", "core", "akit", "--mode", "auto")
        #expect(listed.err.contains("akit is already in the layer."), "\(listed.err)")

        let unknownRequire = await akit("layer", "new", "x", "--requires", "nope")
        #expect(unknownRequire.err.contains("No layer named nope."), "\(unknownRequire.err)")

        let json = await akit("layer", "new", "x", "--json")
        #expect(json.err.contains("--json doesn't go with akit layer."), "\(json.err)")
    }
}

/// The part of `akit import skills --json` the tests read.
private struct ImportJSON: Decodable {
    struct Candidate: Decodable { let name: String }
    let candidates: [Candidate]
    let chosen: [String]
    let copied: [String]?
}
