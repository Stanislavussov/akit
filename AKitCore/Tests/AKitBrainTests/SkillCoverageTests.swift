import Foundation
import Testing
@testable import AKitBrain
@testable import AKitCommandLine

/// Every `akit` command in the usage texts is described in `/akit` or `/akit-context`, so an
/// agent can do what the app does (docs/design/agent-first.md).
struct SkillCoverageTests {
    /// Hidden commands for the harnesses and the Lab worker, not for an agent to run.
    static let service: Set<String> = ["record-session", "rate", "loop-check", "skills resolve", "lab run"]
    /// Prose words that follow a command in the usage text ("after each akit apply and mark").
    static let prose: Set<String> = ["and", "does"]

    static var usages: [String] {
        [AKitCLI.usage, AKitCLI.labUsage, AKitCLI.analysisUsage, AKitCLI.analysisEvaluateUsage, AKitCLI.analysisReportUsage,
         AKitCLI.analysisControlUsage, AKitCLI.analysisLayerSetUsage, AKitCLI.analysisModesUsage, AKitCLI.worklogUsage,
         AKitCLI.skillPortUsage, AKitCLI.mcpUsage, AKitCLI.correctionsUsage, AKitCLI.knowledgeUsage, AKitCLI.reportsUsage,
         AKitCLI.reviewUsage, AKitCLI.reviewConfigUsage, AKitCLI.moveUsage, AKitCLI.translateUsage, AKitCLI.instructionsUsage,
         AKitCLI.instructionsSeenUsage, AKitCLI.instructionsRemoveUsage, AKitCLI.instructionsGlobalUsage,
         AKitCLI.instructionsAnalyzeUsage, AKitCLI.skillSwitchUsage, AKitCLI.builtInUsage, AKitCLI.piUsage, AKitCLI.skillModeUsage,
         AKitCLI.attentionUsage, AKitCLI.flowUsage, AKitCLI.notebookUsage]
    }

    /// `akit A [B]` in a text: one or two lowercase words after `akit`, each `a|b` spelled out.
    static func commands(in text: String) -> Set<String> {
        let word = "(?!akit\\b)[a-z][a-z0-9-]*(?:\\|[a-z][a-z0-9-]*)*"
        // A line may wrap between the words.
        let pattern = try! NSRegularExpression(pattern: "(?<![/.\\w-])akit\\s+(\(word))(?:\\s+(\(word)))?(?![\\w-])")
        var found: Set<String> = []
        for match in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            let first = Range(match.range(at: 1), in: text).map { text[$0].split(separator: "|").map(String.init) } ?? []
            let second = Range(match.range(at: 2), in: text).map { text[$0].split(separator: "|").map(String.init) }?
                .filter { !prose.contains($0) } ?? []
            for a in first {
                if second.isEmpty { found.insert(a) }
                for b in second { found.insert("\(a) \(b)") }
            }
        }
        return found
    }

    @Test func everyCommandIsInASkill() {
        let described = Self.commands(in: AKitSkill.text + "\n" + AKitContextSkill.text)
        let missing = Self.usages.reduce(into: Set<String>()) { $0.formUnion(Self.commands(in: $1)) }
            .subtracting(described).subtracting(Self.service)
        #expect(missing.isEmpty, "Not in /akit or /akit-context: \(missing.sorted().joined(separator: ", "))")
    }

    @Test func commandsSpellOutAlternatives() {
        #expect(Self.commands(in: "Run akit lab new|list ID, then akit plan . (~/.akit/x, /akit help).") == ["lab new", "lab list", "plan"])
    }
}
