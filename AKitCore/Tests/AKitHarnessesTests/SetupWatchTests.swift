import AKitFoundation
import Foundation
import Testing
@testable import AKitHarnesses

/// Which changed paths rescan the app (agent-first.md, step 2), in a temporary fake home.
struct SetupWatchTests {
    let home: URL
    let fm = FileManager.default

    init() throws {
        home = URL(filePath: FileWalk.realPath(fm.temporaryDirectory) ?? fm.temporaryDirectory.path)
            .appending(path: "akit-watch-\(UUID().uuidString)")
        for folder in [".akit/registry", ".agents/skills", ".claude", ".pi/agent/sessions", "brains/work"] {
            try fm.createDirectory(at: home.appending(path: folder), withIntermediateDirectories: true)
        }
    }

    func path(_ relative: String) -> String { home.appending(path: relative).path }

    @Test func settingsAndSkillsCountButSessionsCachesAndGitDont() {
        let watch = SetupWatch(env: HarnessEnvironment(homeDirectory: home), brain: home.appending(path: ".akit/registry"))
        for counted in [".akit/config.json", ".akit/local/skill-modes.json", ".akit/registry/layers/core/layer.yaml",
                        ".agents/skills/tdd/SKILL.md", ".claude/settings.json", ".claude.json", ".pi/agent/settings.json",
                        ".pi/agent/extensions/x/index.ts", ".pi/agent/skills/s/SKILL.md", ".akit/lab/settings.json",
                        ".akit/lab/evals/verdicts/review.json", ".akit/local/knowledge/bases.json", ".akit/local/review/projects/p.yaml",
                        "Library/Application Support/Meetings/settings.json"] {
            #expect(watch.matters(path(counted)), "\(counted)")
        }
        for ignored in [".akit/index/index.sqlite", ".akit/lab/runs/1/run.json", ".akit/local/knowledge/col/note.md",
                        ".akit/local/flows/runs/r/events.jsonl", ".akit/backups/x", ".akit/config.json.lock", ".akit/local/review/runs/1/log.md",
                        ".akit/lab/evals/runs/x.json", ".akit/local/knowledge/bases.json.tmp",
                        ".akit/registry/.git/index", ".claude/projects/p/s.jsonl", ".claude/settings.local.json",
                        ".pi/agent/sessions/s.jsonl", ".pi/agent/npm/x/package.json", ".pi/agent/auth.json", ".claude.json.backup",
                        "Library/Application Support/Meetings/models/ggml.bin"] {
            #expect(!watch.matters(path(ignored)), "\(ignored)")
        }
    }

    @Test func aBrainElsewhereAndALinkedSkillFolderAreWatchedWhereTheyReallyAre() throws {
        try fm.createSymbolicLink(at: home.appending(path: ".claude/skills"), withDestinationURL: home.appending(path: ".agents/skills"))
        let watch = SetupWatch(env: HarnessEnvironment(homeDirectory: home), brain: home.appending(path: "brains/work"))
        #expect(watch.matters(path("brains/work/skills/x/SKILL.md")))
        #expect(!watch.matters(path("brains/other/x")))
        // One root for the link and its target.
        #expect(watch.roots.filter { $0.path == path(".agents/skills") }.count == 1)
        #expect(!watch.roots.contains { $0.path == path(".claude/skills") })
    }
}
