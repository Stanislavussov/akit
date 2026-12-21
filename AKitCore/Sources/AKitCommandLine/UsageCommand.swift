import AKitFoundation
import AKitLab
import Foundation

/// The call log of `akit` itself (docs/design/agent-reports.md, "AKit itself"): each call's
/// command, flag names, exit code, time and error in `~/.akit/local/usage.jsonl`.
extension AKitCLI {
    /// The usage texts: every command `akit` has, as `akit A [B]` lines.
    static var usages: [String] {
        [usage, labUsage, analysisUsage, analysisReportUsage, analysisModesUsage, worklogUsage,
         skillPortUsage, mcpUsage, correctionsUsage, knowledgeUsage, reportsUsage,
         reviewUsage, reviewConfigUsage, moveUsage, translateUsage, instructionsUsage,
         instructionsSeenUsage, instructionsRemoveUsage,
         skillSwitchUsage, builtInUsage, piUsage, skillModeUsage,
         attentionUsage, flowUsage, notebookUsage, papercutUsage]
    }

    /// Prose words that follow a command in the usage text ("after each akit apply and mark").
    static let prose: Set<String> = ["and", "does"]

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

    static let knownCommands: Set<String> = usages.reduce(into: Set<String>()) { $0.formUnion(commands(in: $1)) }

    /// The command a call ran as the usage texts spell it (`kb propose`), else its first word cut
    /// to 24 characters, and its flag names; never an argument's value.
    static func callName(_ arguments: [String]) -> (command: String, flags: [String]) {
        let flags = arguments.filter { $0.hasPrefix("-") && $0.count > 1 }
            .map { String($0.prefix { $0 != "=" }.prefix(40)) }
        let words = arguments.prefix { !$0.hasPrefix("-") }
        guard let first = words.first else { return ("", flags) }
        if words.count > 1, knownCommands.contains("\(first) \(words[words.startIndex + 1])") {
            return ("\(first) \(words[words.startIndex + 1])", flags)
        }
        return (String(first.prefix(24)), flags)
    }

    /// Hidden commands for the harnesses and the Lab worker, not for an agent to run.
    static let serviceCommands: Set<String> = ["record-session", "rate", "loop-check", "compact-save", "compact-note", "skills resolve", "lab run"]

    /// The harnesses' hooks, which run on every session or prompt: not logged. The Lab worker's
    /// `lab run` is.
    static func isHook(_ arguments: [String]) -> Bool {
        let command = callName(arguments).command
        return command != "lab run" && serviceCommands.contains(command)
    }

    /// Writes the call's line; a log that can't be written never fails the call.
    static func logCall(_ arguments: [String], env: HarnessEnvironment, cwd: URL, exit: Int32, ms: Int, error: String?) {
        guard !isHook(arguments) else { return }
        let (command, flags) = callName(arguments)
        try? UsageLog.append([UsageLog.call(command, flags: flags, variables: env.variables, project: cwd, exit: exit, ms: ms, error: error)],
                             env: env)
    }
}
