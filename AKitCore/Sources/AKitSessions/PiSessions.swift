import AKitFoundation
import Foundation

/// Pi session files: `<sessions>/--<cwd with - for />--/<time>_<uuid>.jsonl`, or
/// `<folder>/<time>_<uuid>.jsonl` directly in a folder set by `PI_CODING_AGENT_SESSION_DIR` or `sessionDir`.
/// The first line is a `session` header (id, cwd); the other entries form a tree via
/// `id`/`parentId` so branches live in one file. See docs/session-format.md in Pi.
public enum PiSessions {
    typealias Object = JSONLines.Object

    /// Summaries already read: every refresh lists all sessions.
    private static let summaries = FileMemo<SessionSummary?>()

    static func list(folder: URL) -> [SessionSummary] {
        JSONLines.summaries(of: FileWalk.files(withExtension: "jsonl", inAndBelow: folder)) { summaries.value(of: $0, summary) }
    }

    static func summary(of file: URL) -> SessionSummary? {
        var header: Object?
        var firstPrompt: String?
        var name: String?
        JSONLines.scanHead(of: file) { entry in
            if header == nil, entry["type"] as? String == "session" { header = entry }
            if entry["type"] as? String == "session_info" { name = entry["name"] as? String ?? name }
            if firstPrompt == nil, entry["type"] as? String == "message",
               let message = entry["message"] as? Object, message["role"] as? String == "user" {
                let text = JSONLines.text(of: message["content"]).trimmingCharacters(in: .whitespacesAndNewlines)
                if !text.isEmpty { firstPrompt = text }
            }
            return header != nil && firstPrompt != nil
        }
        guard let header else { return nil }
        // The latest name wins; `/name` may be used late in a long session.
        for entry in JSONLines.tail(of: file) where entry["type"] as? String == "session_info" {
            name = entry["name"] as? String ?? name
        }
        let title = [name, firstPrompt.map { JSONLines.titleLine(SecretFilter.masked(PiLogFormat.promptTitle($0))) }]
            .compactMap { $0 }.first { !$0.isEmpty } ?? "Untitled session"
        let info = JSONLines.fileInfo(file)
        return SessionSummary(harness: .pi, file: file, title: title,
                              project: (header["cwd"] as? String).map { URL(filePath: $0, directoryHint: .isDirectory) },
                              started: JSONLines.date(header["timestamp"]), modified: info.modified, size: info.size)
    }

    // MARK: - Transcript

    static func transcript(of file: URL) throws -> SessionTranscript {
        let entries = try JSONLines.objects(in: try Data(contentsOf: file)).filter { $0["type"] as? String != "session" }
        var builder = TranscriptBuilder()
        var secretCalls = Set<String>()
        // A run rated again or taken back has several rating entries, not always in a row (a
        // model switch may sit between them): the last one per anchor counts. Each sits after the
        // item that ends its anchor entry, so a rating written later or elsewhere still lands
        // under its run, and one whose run is off the active branch has no place.
        var ratings: [(key: String, entry: Object)] = []
        for (index, entry) in activeBranch(entries).enumerated() {
            if let data = ratingData(entry) {
                let key = (data["anchor"] as? String).map { "a:\($0)" } ?? "#\(index)"
                ratings.removeAll { $0.key == key }
                ratings.append((key, entry))
                continue
            }
            add(entry, secretCalls: &secretCalls, to: &builder)
            if let id = entry["id"] as? String, let item = builder.items.last?.id { builder.endItems[id] = item }
        }
        for (_, entry) in ratings { addRating(entry, to: &builder) }
        // Usage counts every response in the file: abandoned branches were paid for too.
        for entry in entries {
            recordUsage(entry, in: &builder.usage)
        }
        return builder.transcript
    }

    /// Pi's `pi -p --mode json` stream (a Lab agent's `agent.jsonl`) as a transcript: each
    /// finished message (`message_end`) goes through the same code as a message entry of the
    /// session log, so a check reads a Lab agent's run exactly like an indexed session. A stream
    /// has no branches; lines that aren't JSON (Pi's own notices) are skipped.
    public static func transcript(ofStream lines: [String]) -> SessionTranscript {
        var builder = TranscriptBuilder()
        var secretCalls = Set<String>()
        for line in lines where line.hasPrefix("{") {
            guard let event = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? Object,
                  event["type"] as? String == "message_end", let message = event["message"] as? Object else { continue }
            addMessage(message, at: JSONLines.date(message["timestamp"]), secretCalls: &secretCalls, to: &builder)
            recordUsage(["type": "message", "message": message], in: &builder.usage)
        }
        return builder.transcript
    }

    /// `message.usage` of an assistant message: input, output, cacheRead, cacheWrite, cost.total.
    private static func recordUsage(_ entry: Object, in counter: inout UsageCounter) {
        guard entry["type"] as? String == "message", let message = entry["message"] as? Object,
              message["role"] as? String == "assistant", let usage = message["usage"] as? Object else { return }
        counter.record(id: entry["id"] as? String, model: message["model"] as? String,
                       provider: message["provider"] as? String, tokens: PiLogFormat.tokens(fromPiUsage: usage),
                       cost: PiLogFormat.cost(fromPiUsage: usage))
    }

    /// Entries from the root to the current leaf (the last entry written).
    /// Abandoned branches are left out. Without ids (old v1 files) all entries are kept.
    static func activeBranch(_ entries: [Object]) -> [Object] {
        var byID: [String: Object] = [:]
        for entry in entries {
            if let id = entry["id"] as? String { byID[id] = entry }
        }
        guard let leaf = entries.last(where: { $0["id"] is String }) else { return entries }
        var path: [Object] = []
        var seen = Set<String>()
        var current: Object? = leaf
        while let entry = current, let id = entry["id"] as? String, seen.insert(id).inserted {
            path.append(entry)
            current = (entry["parentId"] as? String).flatMap { byID[$0] }
        }
        return path.reversed()
    }

    /// AKit's Pi extension writes `{rating, text?, anchor}` as a custom entry `akit-rating` after
    /// each rating, change and take-back (`none`). Custom entries never reach the model.
    static let ratingType = "akit-rating"

    private static func ratingData(_ entry: Object) -> Object? {
        guard entry["type"] as? String == "custom", entry["customType"] as? String == ratingType else { return nil }
        return entry["data"] as? Object
    }

    private static func addRating(_ entry: Object, to builder: inout TranscriptBuilder) {
        guard let data = ratingData(entry), let rating = data["rating"] as? String, rating == "good" || rating == "bad" else { return }
        let anchor = data["anchor"] as? String
        builder.addRating(rating, anchor: anchor, comment: data["text"] as? String, at: JSONLines.date(entry["timestamp"]),
                          after: anchor.flatMap { builder.endItems[$0] })
    }

    private static func add(_ entry: Object, secretCalls: inout Set<String>, to builder: inout TranscriptBuilder) {
        let time = JSONLines.date(entry["timestamp"])
        switch entry["type"] as? String {
        case "message":
            guard let message = entry["message"] as? Object else { return }
            addMessage(message, key: entry["id"] as? String, at: time, secretCalls: &secretCalls, to: &builder)
        case "model_change":
            let model = [entry["provider"] as? String, entry["modelId"] as? String].compactMap { $0 }.joined(separator: "/")
            builder.add(.event("Model"), model, at: time)
        case "thinking_level_change":
            builder.add(.event("Thinking level"), entry["thinkingLevel"] as? String ?? "", at: time)
        case "compaction":
            builder.toolTrace.compaction()
            builder.add(.event("Compacted"), entry["summary"] as? String ?? "", at: time)
        case "branch_summary":
            builder.add(.event("Branch summary"), entry["summary"] as? String ?? "", at: time)
        case "custom_message":
            guard entry["display"] as? Bool != false else { return }
            builder.add(.event(entry["customType"] as? String ?? "Extension"), JSONLines.text(of: entry["content"]), at: time)
        default:
            break // custom (extension state), label, session_info: not part of the conversation
        }
    }

    /// `secretCalls`: ids of tool calls that touched a secrets file; their results are hidden.
    private static func addMessage(_ message: Object, key: String? = nil, at time: Date?, secretCalls: inout Set<String>,
                                   to builder: inout TranscriptBuilder) {
        switch message["role"] as? String {
        case "user":
            builder.add(.user, JSONLines.text(of: message["content"]), at: time)
        case "assistant":
            builder.noteModel(message["model"] as? String)
            if let usage = message["usage"] as? Object {
                builder.toolTrace.response(key: key, tokens: PiLogFormat.tokens(fromPiUsage: usage),
                                           cost: PiLogFormat.cost(fromPiUsage: usage))
            }
            for block in message["content"] as? [Object] ?? [] {
                switch block["type"] as? String {
                case "text":
                    builder.add(.assistant, block["text"] as? String ?? "", at: time)
                case "thinking":
                    builder.add(.thinking, stripANSI(block["thinking"] as? String ?? ""), at: time)
                case "toolCall":
                    if let id = block["id"] as? String, SecretFilter.readsSecretFile(block["arguments"]) { secretCalls.insert(id) }
                    if let id = block["id"] as? String {
                        builder.toolTrace.call(id: id, tool: ToolCosts.key(tool: block["name"] as? String ?? "tool",
                                                                           input: block["arguments"]))
                    }
                    builder.add(.toolCall(name: block["name"] as? String ?? "tool"),
                                JSONLines.pretty(SecretFilter.redactedInput(block["arguments"])), at: time)
                default:
                    break
                }
            }
            if let error = message["errorMessage"] as? String {
                builder.add(.event("Error"), error, at: time)
            }
        case "toolResult":
            let hidden = (message["toolCallId"] as? String).map(secretCalls.contains) ?? false
            if let id = message["toolCallId"] as? String {
                builder.toolTrace.result(id: id, length: JSONLines.text(of: message["content"]).count)
            }
            builder.addToolOutput(.toolResult(name: message["toolName"] as? String, isError: message["isError"] as? Bool == true),
                                  JSONLines.text(of: message["content"]), readSecretFile: hidden, at: time)
        case "bashExecution":
            let command = message["command"] as? String ?? ""
            let output = SecretFilter.commandReadsSecretFile(command) ? SecretFilter.hiddenOutput : message["output"] as? String ?? ""
            builder.add(.event("Shell"), "$ \(command)\n\(output)", at: time)
        case "custom":
            guard message["display"] as? Bool != false else { return }
            builder.add(.event(message["customType"] as? String ?? "Extension"), JSONLines.text(of: message["content"]), at: time)
        case "branchSummary", "compactionSummary":
            builder.add(.event("Summary"), message["summary"] as? String ?? "", at: time)
        default:
            break
        }
    }

    /// Some models' thinking is stored with terminal color codes.
    static func stripANSI(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{1B}\\[[0-9;]*m", with: "", options: .regularExpression)
    }
}
