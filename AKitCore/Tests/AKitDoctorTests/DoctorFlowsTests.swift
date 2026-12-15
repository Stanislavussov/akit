import Foundation
import Testing
import AKitFoundation
@testable import AKitDoctor

/// `akit doctor`'s Flows lines: each project with flows keeps `/.pi/akit-flow` out of git.
struct DoctorFlowsTests {
    @Test func theExcludeOfRunRecordsIsChecked() async throws {
        let fm = FileManager.default
        let home = fm.temporaryDirectory.appending(path: "akit-doctor-flows-\(UUID().uuidString)")
        let project = home.appending(path: "Projects/app")
        try fm.createDirectory(at: project.appending(path: ".pi/flows"), withIntermediateDirectories: true)
        let env = HarnessEnvironment(homeDirectory: home, variables: ["HOME": home.path])
        let git = ProcessRunner.runAndWait(URL(filePath: "/usr/bin/git"), arguments: ["-C", project.path, "init", "-q"],
                                           environment: env.variables, timeout: 30)
        #expect(git?.succeeded == true)
        var lines = await Doctor.flowLines(nil, projects: [project], env: env, tilde: { $0.lastPathComponent })
        #expect(lines.contains("  no Pi: flows run in Pi only"))
        #expect(lines.contains { $0.hasPrefix("! app: /.pi/akit-flow is not in .git/info/exclude") })
        let exclude = project.appending(path: ".git/info/exclude")
        try fm.createDirectory(at: exclude.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("# >>> akit flows (run records of AKit flows; managed by AKit)\n/.pi/akit-flow\n# <<< akit flows\n".utf8).write(to: exclude)
        lines = await Doctor.flowLines(nil, projects: [project], env: env, tilde: { $0.lastPathComponent })
        #expect(lines.contains("  app: run records kept out of git"))
    }

    /// An old run worktree is named only when git lists changes in it: one whose repository is
    /// gone can't be committed in, so the line's advice couldn't be followed.
    @Test func onlyAnOldWorktreeWithChangesIsNamed() async throws {
        let fm = FileManager.default
        let home = URL(filePath: FileWalk.realPath(fm.temporaryDirectory) ?? fm.temporaryDirectory.path).appending(path: "akit-doctor-trees-\(UUID().uuidString)")
        let project = home.appending(path: "Projects/app")
        let env = HarnessEnvironment(homeDirectory: home, variables: ["HOME": home.path, "GIT_AUTHOR_NAME": "T", "GIT_AUTHOR_EMAIL": "t@example.com",
                                                                     "GIT_COMMITTER_NAME": "T", "GIT_COMMITTER_EMAIL": "t@example.com"])
        try fm.createDirectory(at: project, withIntermediateDirectories: true)
        func git(_ args: String...) throws {
            let result = try #require(ProcessRunner.runAndWait(URL(filePath: "/usr/bin/git"), arguments: ["-C", project.path] + args,
                                                               environment: env.variables, timeout: 30))
            #expect(result.succeeded, "git \(args): \(result.output)")
        }
        try git("init", "-q", "-b", "main")
        try git("commit", "-q", "--allow-empty", "-m", "init")
        let root = home.appending(path: ".akit/local/flows/runs")
        let dirty = root.appending(path: "20261001-0900-dirty/worktree")
        try fm.createDirectory(at: dirty.deletingLastPathComponent(), withIntermediateDirectories: true)
        try git("worktree", "add", "-q", "-b", "akit-flow/dirty", dirty.path)
        try Data("draft".utf8).write(to: dirty.appending(path: "notes.txt"))
        // The worktree of a repository deleted since: its `.git` names a folder that is gone.
        let gone = root.appending(path: "20261001-0900-gone/worktree")
        try fm.createDirectory(at: gone, withIntermediateDirectories: true)
        try Data("gitdir: \(home.path)/Deleted/.git/worktrees/worktree\n".utf8).write(to: gone.appending(path: ".git"))
        // Both last used a month ago.
        let monthAgo = Date.now.addingTimeInterval(-30 * 86_400)
        let gitDir = try #require(GitCheckout.at(dirty)?.gitDir)
        for file in [dirty, gone, gitDir.appending(path: "HEAD"), gitDir.appending(path: "index")] where fm.fileExists(atPath: file.path) {
            try fm.setAttributes([.modificationDate: monthAgo], ofItemAtPath: file.path)
        }
        let lines = await Doctor.flowLines(nil, projects: [], env: env, tilde: { $0.deletingLastPathComponent().lastPathComponent })
        #expect(lines.contains("! run worktree 20261001-0900-dirty is over 14 days old with uncommitted changes; kept. Commit or discard them there, then it is removed."),
                "\(lines)")
        #expect(!lines.contains { $0.contains("20261001-0900-gone") }, "\(lines)")
    }
}
