import Foundation
import Testing
@testable import AKitLab

struct DeniedCommandsTests {
    /// Every Makefile target of AKit that installs AKit or starts it (or another app) is
    /// denied in AKit's own repository.
    @Test func everyMakefileTargetThatLaunchesOrInstallsIsDenied() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let makefile = try String(contentsOf: root.appending(path: "Makefile"), encoding: .utf8)
        var recipes: [String: String] = [:]
        var target: String?
        for line in makefile.split(separator: "\n", omittingEmptySubsequences: false) {
            if let match = line.firstMatch(of: /^([a-z][a-z-]*):/) {
                target = String(match.1)
                recipes[String(match.1), default: ""] = ""
            } else if line.hasPrefix("\t"), let target {
                recipes[target, default: ""] += line + "\n"
            }
        }
        #expect(recipes.count > 5, "\(recipes.keys)")
        // Only reads the installed app's BuildInfo.plist.
        let readOnly: Set = ["installed-version"]
        let launches = recipes.filter { name, recipe in
            !readOnly.contains(name) && (name.firstMatch(of: /^(run|restart|snapshot|install.*|(guide-)?screenshots|open)$/) != nil
                || ["open ", "MacOS/AKit", "/Applications", ".local/bin", "screenshots.sh", "pkill"].contains { recipe.contains($0) })
        }.keys.sorted()
        #expect(Set(launches) == ["guide-screenshots", "install", "install-cli", "install-dist", "open", "restart", "run", "screenshots", "snapshot"], "\(launches)")
        for name in launches { #expect(DeniedCommands.akit.contains("make \(name)"), "make \(name)") }
    }

    @Test func onlyAKitsOwnRepositoryDeniesCommands() throws {
        let repo = FileManager.default.temporaryDirectory.appending(path: "akit-denied-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: repo) }
        try FileManager.default.createDirectory(at: repo, withIntermediateDirectories: true)
        #expect(DeniedCommands.defaults(repo: repo).isEmpty)
        try FileManager.default.createDirectory(at: repo.appending(path: "AKitCore"), withIntermediateDirectories: true)
        try Data().write(to: repo.appending(path: "AKitCore/Package.swift"))
        #expect(DeniedCommands.defaults(repo: repo) == DeniedCommands.akit)
        #expect(DeniedCommands.disallowedTools(["make run"]) == ["Bash(make run:*)"])
    }
}
