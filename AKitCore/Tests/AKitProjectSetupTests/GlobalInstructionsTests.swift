import Foundation
import Testing
import AKitBrain
import AKitFoundation
import AKitInstructions
@testable import AKitProjectSetup

/// The core text's editing that Corrections uses.
struct GlobalInstructionsTests {
    let move: SkillMoveTests
    var f: GitProjectFixture { move.f }

    init() throws { move = try SkillMoveTests() }

    @Test func editIsRefusedWhenCoreChangedSinceThePreviewOrTheTextHasMarkers() async throws {
        try move.harnesses()
        let brain = try await f.setUpBrain()
        #expect(throws: GlobalInstructions.Failure.self) {
            try GlobalInstructions.editing(to: "\(InstructionText.akitStart)\nx\n", brain: brain)
        }
        let plan = try GlobalInstructions.editing(to: "## A\none\n", brain: brain)
        let other = try GlobalInstructions.editing(to: "## B\ntwo\n", brain: brain)
        try await GlobalInstructions.commit(other, brain: brain, env: f.env)
        await #expect(throws: GlobalInstructions.Failure.self) {
            try await GlobalInstructions.commit(plan, brain: brain, env: f.env)
        }
    }
}
