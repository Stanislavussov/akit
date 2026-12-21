import Foundation
import Testing
@testable import AKitBrain
@testable import AKitCommandLine

/// Every `akit` command in the usage texts is described in `/akit` or `/akit-context`, so an
/// agent can do what the app does (docs/design/agent-first.md).
struct SkillCoverageTests {
    @Test func everyCommandIsInASkill() {
        let described = AKitCLI.commands(in: AKitSkill.text + "\n" + AKitContextSkill.text)
        let missing = AKitCLI.knownCommands.subtracting(described).subtracting(AKitCLI.serviceCommands)
        #expect(missing.isEmpty, "Not in /akit or /akit-context: \(missing.sorted().joined(separator: ", "))")
    }

    @Test func commandsSpellOutAlternatives() {
        #expect(AKitCLI.commands(in: "Run akit lab new|list ID, then akit plan . (~/.akit/x, /akit help).") == ["lab new", "lab list", "plan"])
    }
}
