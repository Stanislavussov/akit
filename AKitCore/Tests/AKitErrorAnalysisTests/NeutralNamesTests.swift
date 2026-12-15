import Foundation
import Testing
import AKitFoundation
@testable import AKitHelp
@testable import AKitErrorAnalysis

/// What Ask AKit may send for modes: no words from sessions.
struct NeutralNamesTests {
    @Test func anEmergentModeIsNamedWithoutItsWords() {
        let id = Clustering.slug("Edits files without running the build", taken: [])
        let emergent = Mode(id: id, name: "Edits files without running the build", definition: "d")
        #expect(emergent.neutralName.hasPrefix("an emergent failure mode #"))
        #expect(!emergent.neutralName.contains("edits") && emergent.neutralName.count < 40)
        // Two modes stay apart.
        let other = Mode(id: id + "-2", name: "x", definition: "d")
        #expect(other.neutralName != emergent.neutralName)
        let seed = Mode(id: "no-build-after-swift-edit", name: "No build", definition: "d", origin: .seedPrior)
        #expect(seed.neutralName == "no-build-after-swift-edit")
    }

    /// The backstop is structural: the ids themselves, as AKit makes them, are caught.
    @Test func theBackstopCatchesRealIDs() {
        let mode = Mode(id: Clustering.slug("Declares the work done without running the tests again", taken: []), name: "Renamed", definition: "d")
        let seed = Mode(id: "no-build-after-swift-edit", name: "No build", definition: "d", origin: .seedPrior)
        let ids = Mode.sessionDerivedIDs([mode, seed])
        #expect(ids == [mode.id])
        let context = AskContext(screen: "analysis", screenTitle: "Error Analysis", summary: "Oracle: \(mode.id): present",
                                 element: .init(title: "Mode \(mode.id)", facts: "Mode: \(seed.id)"))
        let clean = context.redacting([], ids: ids)
        #expect(clean.summary == "Oracle: \(AskContext.redacted): present")
        #expect(clean.element?.title == "Mode \(AskContext.redacted)")
        // A seed's id stays.
        #expect(clean.element?.facts == "Mode: \(seed.id)")
    }

    /// Short ids count too, as exact tokens; a plain word that equals part of one doesn't.
    @Test func shortIDsAreCaughtAsExactTokens() {
        let task = "export-1a2b"
        let mode = Clustering.slug("Over-reading", taken: [])
        #expect(mode == "over-reading")
        let context = AskContext(screen: "analysis", screenTitle: "Error Analysis", summary: "Export… button\nTask \(task) ok\nMode \(mode): present",
                                 element: .init(title: "Over reading and EXPORT", facts: "Path: x/\(task)/y\nNot \(task)-2 nor pre\(mode)"))
        let clean = context.redacting([], ids: [task, mode])
        #expect(clean.summary == "Export… button\nTask \(AskContext.redacted) ok\nMode \(AskContext.redacted): present")
        #expect(clean.element?.title == "Over reading and EXPORT")
        // Bounded by "/" it is a token; inside a longer id or word it isn't.
        #expect(clean.element?.facts == "Path: x/\(AskContext.redacted)/y\nNot \(task)-2 nor pre\(mode)")
    }

    /// An emergent mode's name counts whatever its length, as a whole word sequence.
    @Test func shortModeNamesAreCaughtAsWordSequences() {
        let context = AskContext(screen: "analysis", screenTitle: "Error Analysis", summary: "Mode: Scope creep (12 notes)\nScope: all projects",
                                 element: .init(title: "scope-creep", facts: "Scoped creeping"))
        let clean = context.redacting([], names: ["Scope creep"])
        #expect(clean.summary == "Mode: \(AskContext.redacted) (12 notes)\nScope: all projects")
        #expect(clean.element?.title == AskContext.redacted)
        #expect(clean.element?.facts == "Scoped creeping")
    }

    /// The backstop reads the saved modes without setting anything up, and says when the file
    /// is there but can't be read.
    @Test func storedModesAreReadOnlyAndStrict() throws {
        let home = FileManager.default.temporaryDirectory.appending(path: "akit-stored-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: home) }
        let env = HarnessEnvironment(homeDirectory: home, variables: ["HOME": home.path], executableSearchPaths: [])
        #expect(try ModeStore(env: env).storedModes().isEmpty)
        // Nothing was created: no repository, no seeds.
        #expect(!FileManager.default.fileExists(atPath: AnalysisPaths(env: env).folder.path))
        let modes = AnalysisPaths(env: env).modesFile
        try FileManager.default.createDirectory(at: modes.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: modes)
        #expect(throws: ModeStore.Failure.self) { try ModeStore(env: env).storedModes() }
    }
}
