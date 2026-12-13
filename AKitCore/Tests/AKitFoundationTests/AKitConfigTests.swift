import Foundation
import Testing
@testable import AKitFoundation

/// `~/.akit/config.json`, the settings the app and the command share, in a temporary fake home.
struct AKitConfigTests {
    let home = FileManager.default.temporaryDirectory.appending(path: "akit-config-\(UUID().uuidString)")

    func env(_ variables: [String: String] = [:]) -> HarnessEnvironment { HarnessEnvironment(homeDirectory: home, variables: variables) }

    @Test func noFileMeansTheDefaultsAndUpdateSavesOnlyWhatIsSet() throws {
        #expect(try AKitConfig.load(env: env()) == AKitConfig())
        try AKitConfig.update(env: env()) { $0.projectRoots = ["~/Work", "~/Projects"] }
        let text = try String(contentsOf: AKitConfig.file(env: env()), encoding: .utf8)
        #expect(text.contains("~/Work") && !text.contains("brain"))
        try AKitConfig.update(env: env()) { $0.brain = "~/brains/work" }
        #expect(try AKitConfig.load(env: env()) == AKitConfig(brain: "~/brains/work", projectRoots: ["~/Work", "~/Projects"]))
        try AKitConfig.update(env: env()) { $0.projectRoots = nil }
        #expect(try AKitConfig.load(env: env()) == AKitConfig(brain: "~/brains/work"))
    }

    @Test func anUnreadableFileIsReportedAndNeverReplaced() throws {
        let file = AKitConfig.file(env: env())
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let wrongType = #"{"projectRoots": "~/Work"}"#
        try Data(wrongType.utf8).write(to: file)
        #expect(throws: AKitConfig.Failure.self) { try AKitConfig.load(env: env()) }
        #expect(throws: AKitConfig.Failure.self) { try AKitConfig.update(env: env()) { $0.brain = "~/b" } }
        #expect(throws: AKitConfig.Failure.self) { try AKitConfig.projectRoots(env: env(), app: nil, defaults: ["~/Projects"]) }
        #expect(try String(contentsOf: file, encoding: .utf8) == wrongType)
    }

    @Test func projectRootsComeFromTheVariableThenTheConfigThenTheAppThenTheDefaults() throws {
        let defaults = ["~/Projects"]
        #expect(try AKitConfig.projectRoots(env: env(), app: nil, defaults: defaults) == .init(roots: defaults, source: .defaults))
        #expect(try AKitConfig.projectRoots(env: env(), app: [], defaults: defaults).source == .defaults)
        #expect(try AKitConfig.projectRoots(env: env(), app: ["~/Old"], defaults: defaults) == .init(roots: ["~/Old"], source: .app))
        try AKitConfig.update(env: env()) { $0.projectRoots = ["~/Work", "~/Code"] }
        #expect(try AKitConfig.projectRoots(env: env(), app: ["~/Old"], defaults: defaults) == .init(roots: ["~/Work", "~/Code"], source: .config))
        #expect(try AKitConfig.projectRoots(env: env(["AKIT_PROJECTS_ROOT": "~/One"]), app: ["~/Old"], defaults: defaults)
                == .init(roots: ["~/One"], source: .environment))
        #expect(try AKitConfig.projectRoots(env: env(["AKIT_PROJECTS_ROOT": ""]), app: nil, defaults: defaults).source == .config)
        try AKitConfig.update(env: env()) { $0.projectRoots = [] }
        #expect(try AKitConfig.projectRoots(env: env(), app: nil, defaults: defaults).source == .defaults)
    }
}
