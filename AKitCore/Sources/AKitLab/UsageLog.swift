import AKitFoundation
import AKitModel
import Foundation

/// What went wrong in which part of AKit, seen by AKit itself (docs/design/agent-reports.md,
/// "AKit itself"): one JSON line per `akit` call, per error the app shows and per screen the app
/// opens, in `~/.akit/local/usage.jsonl`, this Mac only, appended in one write as the papercuts.
public enum UsageLog {
    public enum Kind: String, Codable, Sendable {
        /// An `akit` call; `part` is its command (`kb propose`).
        case cli
        /// An error the app showed; `part` is the view's file (`InstructionsView`).
        case app
        /// A screen the app opened; `part` is the screen.
        case screen
    }

    public struct Record: Codable, Sendable, Equatable {
        public let time: Date
        public let kind: Kind
        public let part: String
        /// An `akit` call's flag names, never their values.
        public var flags: [String]?
        /// The app's function that showed the error.
        public var action: String?
        public var harness: String?
        public var session: String?
        /// The folder `akit` ran in.
        public var project: String?
        public var exit: Int32?
        public var ms: Int?
        /// The last error line, masked and cut like a papercut's field.
        public var error: String?
        /// True for a call `backfill` found in a past session.
        public var fromSession: Bool?

        public init(time: Date, kind: Kind, part: String, flags: [String]? = nil, action: String? = nil, harness: String? = nil,
                    session: String? = nil, project: String? = nil, exit: Int32? = nil, ms: Int? = nil, error: String? = nil,
                    fromSession: Bool? = nil) {
            self.time = time
            self.kind = kind
            self.part = part
            self.flags = flags
            self.action = action
            self.harness = harness
            self.session = session
            self.project = project
            self.exit = exit
            self.ms = ms
            self.error = error.map(Papercuts.clean)
            self.fromSession = fromSession
        }

        public var failed: Bool { kind == .app || (exit ?? 0) != 0 }
    }

    public static func file(env: HarnessEnvironment) -> URL {
        env.homeDirectory.appending(path: ".akit/local/usage.jsonl")
    }

    /// An `akit` call, with the harness and session from the variables the agent's shell has.
    public static func call(_ command: String, flags: [String], variables: [String: String], project: URL, exit: Int32,
                            ms: Int, error: String?, now: Date = .now) -> Record {
        let (harness, session) = Papercuts.origin(variables)
        return Record(time: now, kind: .cli, part: command, flags: flags, harness: harness, session: session, project: project.path,
                      exit: exit, ms: ms, error: exit == 0 ? nil : error)
    }

    public static func append(_ records: [Record], env: HarnessEnvironment) throws {
        guard !records.isEmpty else { return }
        var lines = Data()
        for record in records {
            lines.append(try Papercuts.encoder.encode(record))
            lines.append(0x0A)
        }
        try AppendOnly.write(lines, to: file(env: env))
    }

    /// Every record, oldest first; a line that doesn't parse is skipped.
    public static func records(env: HarnessEnvironment) -> [Record] {
        guard let data = try? Data(contentsOf: file(env: env)) else { return [] }
        return data.split(separator: 0x0A).compactMap { try? Papercuts.decoder.decode(Record.self, from: Data($0)) }
            .sorted { $0.time < $1.time }
    }

    // MARK: - Report

    public struct Part: Sendable, Equatable {
        public let kind: Kind
        public let name: String
        /// Calls, errors shown or screens opened.
        public var count = 0
        public var failures = 0
        /// The same command again in the same session within `retryWindow` of its failure.
        public var retried = 0
        /// `--help` on the same command within `retryWindow` of its failure.
        public var helpAfterFailure = 0
        public var slowestMs: Int?
        /// The errors by how often they came, the most common first.
        public var errors: [(text: String, count: Int)] = []

        public static func == (lhs: Part, rhs: Part) -> Bool {
            lhs.kind == rhs.kind && lhs.name == rhs.name && lhs.count == rhs.count && lhs.failures == rhs.failures
                && lhs.retried == rhs.retried && lhs.helpAfterFailure == rhs.helpAfterFailure && lhs.slowestMs == rhs.slowestMs
                && lhs.errors.map(\.text) == rhs.errors.map(\.text) && lhs.errors.map(\.count) == rhs.errors.map(\.count)
        }
    }

    public static let retryWindow: TimeInterval = 5 * 60

    /// The records since `since` by part, the most failures first, then the most used.
    public static func parts(_ records: [Record], since: Date) -> [Part] {
        let recent = records.filter { $0.time >= since }
        let followUps = followUps(recent)
        return Dictionary(grouping: recent.indices) { PartKey(kind: recent[$0].kind, name: recent[$0].part) }
            .map { key, indices in part(key, indices.map { (recent[$0], followUps[$0]) }) }
            .sorted { ($0.failures, $0.count, $1.name) > ($1.failures, $1.count, $0.name) }
    }

    private struct PartKey: Hashable {
        let kind: Kind
        let name: String
    }

    private static func part(_ key: PartKey, _ records: [(record: Record, followUp: FollowUp?)]) -> Part {
        var part = Part(kind: key.kind, name: key.name)
        part.count = records.count
        part.failures = records.filter(\.record.failed).count
        part.retried = records.filter { $0.followUp == .retry }.count
        part.helpAfterFailure = records.filter { $0.followUp == .help }.count
        part.slowestMs = records.compactMap(\.record.ms).max()
        let errors = Dictionary(grouping: records.compactMap(\.record.error), by: { $0 }).mapValues(\.count)
        part.errors = errors.map { (text: $0.key, count: $0.value) }.sorted { ($0.count, $1.text) > ($1.count, $0.text) }
        return part
    }

    private enum FollowUp { case retry, help }

    /// What came next after each failed call, by the failed record's place in `records`: the
    /// next call of the same session (or folder, outside a harness) within `retryWindow`, when it
    /// is the same command again or `--help` on its first word.
    private static func followUps(_ records: [Record]) -> [FollowUp?] {
        var result = [FollowUp?](repeating: nil, count: records.count)
        let calls = records.indices.filter { records[$0].kind == .cli }
        let byOrigin = Dictionary(grouping: calls) { records[$0].session ?? records[$0].project ?? "" }
        for sequence in byOrigin.values {
            for (failed, next) in zip(sequence, sequence.dropFirst()) where records[failed].failed {
                result[failed] = followUp(after: records[failed], next: records[next])
            }
        }
        return result
    }

    private static func followUp(after failed: Record, next: Record) -> FollowUp? {
        guard next.time.timeIntervalSince(failed.time) <= retryWindow else { return nil }
        let isHelp = next.flags?.contains { $0 == "--help" || $0 == "-h" } == true
        let firstWord = failed.part.split(separator: " ").first.map(String.init) ?? failed.part
        if isHelp && next.part.hasPrefix(firstWord) { return .help }
        return next.part == failed.part ? .retry : nil
    }

    // MARK: - Past sessions

    /// One `akit` call an agent ran in a shell tool, found in a session log.
    public struct SessionCall: Sendable, Equatable {
        public let time: Date
        public let harness: String
        public let session: String?
        public let project: String?
        /// The words after `akit`, split on spaces (quotes are not undone).
        public let arguments: [String]
        public let failed: Bool
        public let error: String?
        public let ms: Int?
    }

    /// The `akit` calls of the Pi and Claude Code sessions changed since `since`, oldest first.
    public static func sessionCalls(env: HarnessEnvironment, since: Date) -> [SessionCall] {
        let claude = logs(in: env.homeDirectory.appending(path: ".claude/projects"), since: since)
            .flatMap { claudeCalls(in: $0) }
        let pi = logs(in: env.homeDirectory.appending(path: ".pi/agent/sessions"), since: since)
            .flatMap { piCalls(in: $0) }
        return (claude + pi).filter { $0.time >= since }.sorted { $0.time < $1.time }
    }

    /// The `.jsonl` files one folder below `root` changed since `since`; `root` may be a link.
    static func logs(in root: URL, since: Date) -> [URL] {
        let folders = (try? FileManager.default.contentsOfDirectory(at: root.resolvingSymlinksInPath(), includingPropertiesForKeys: nil)) ?? []
        return folders.flatMap { folder in
            ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [])
                .filter { $0.pathExtension == "jsonl" && JSONLines.fileInfo($0).modified >= since }
        }
    }

    private static let akitBytes = Data("akit".utf8)

    /// Claude Code: a `Bash` `tool_use` in an assistant entry, its `tool_result` (`is_error`) in a
    /// later user entry.
    static func claudeCalls(in file: URL) -> [SessionCall] {
        guard let data = try? Data(contentsOf: file) else { return [] }
        var pending: [String: (time: Date, command: String, session: String?, project: String?)] = [:]
        var calls: [SessionCall] = []
        for line in data.split(separator: 0x0A) where JSONLines.contains(line, akitBytes) || !pending.isEmpty {
            guard let entry = JSONLines.decode(line), let message = entry["message"] as? JSONLines.Object,
                  let blocks = message["content"] as? [JSONLines.Object] else { continue }
            for block in blocks {
                if block["type"] as? String == "tool_use", block["name"] as? String == "Bash",
                   let id = block["id"] as? String, let command = (block["input"] as? JSONLines.Object)?["command"] as? String,
                   let time = JSONLines.date(entry["timestamp"]) {
                    pending[id] = (time, command, entry["sessionId"] as? String, entry["cwd"] as? String)
                } else if block["type"] as? String == "tool_result", let id = block["tool_use_id"] as? String, let call = pending.removeValue(forKey: id) {
                    calls += akitCalls(in: call.command, output: JSONLines.text(of: block["content"]), failed: block["is_error"] as? Bool == true,
                                       time: call.time, harness: HarnessID.claudeCode.rawValue, session: call.session, project: call.project, ms: nil)
                }
            }
        }
        return calls
    }

    /// Pi: a `bash` `toolCall` in an assistant message, its `toolResult` (`isError`, `durationMs`)
    /// in a later one; the session's id and folder in its first entry.
    static func piCalls(in file: URL) -> [SessionCall] {
        guard let data = try? Data(contentsOf: file) else { return [] }
        var session: String?, project: String?
        var pending: [String: (time: Date, command: String)] = [:]
        var calls: [SessionCall] = []
        for line in data.split(separator: 0x0A) {
            guard let entry = JSONLines.decode(line) else { continue }
            if entry["type"] as? String == "session" {
                session = entry["id"] as? String
                project = entry["cwd"] as? String
                continue
            }
            guard JSONLines.contains(line, akitBytes) || !pending.isEmpty, let message = entry["message"] as? JSONLines.Object else { continue }
            let time = JSONLines.date(entry["timestamp"]) ?? JSONLines.date(message["timestamp"])
            if message["role"] as? String == "assistant", let time {
                for block in message["content"] as? [JSONLines.Object] ?? [] where block["type"] as? String == "toolCall" && block["name"] as? String == "bash" {
                    guard let id = block["id"] as? String, let command = (block["arguments"] as? JSONLines.Object)?["command"] as? String,
                          command.contains("akit") else { continue }
                    pending[id] = (time, command)
                }
            } else if message["role"] as? String == "toolResult", let id = message["toolCallId"] as? String, let call = pending.removeValue(forKey: id) {
                calls += akitCalls(in: call.command, output: JSONLines.text(of: message["content"]), failed: message["isError"] as? Bool == true,
                                   time: call.time, harness: HarnessID.pi.rawValue, session: session, project: project,
                                   ms: message["durationMs"] as? Int)
            }
        }
        return calls
    }

    /// `akit` at the start of a shell line or after `;`, `&&`, `||`, `|`, `(` or `$(`.
    nonisolated(unsafe) private static let invocation = /(?:^|[;&|(]\s*|\$\(\s*)akit[ \t]+([^;&|)\n]*)/.anchorsMatchLineEndings()
    /// A shell line that is one `akit` call and nothing else (no pipe, `;`, `&&`, `||`, `$(`).
    nonisolated(unsafe) private static let aloneCall = /akit[ \t][^;&|$\n]*/
    /// The error line `akit` prints: `akit: …` or `akit <command>: …`.
    nonisolated(unsafe) private static let errorLine = /^akit(?: [a-z-]+)?: .+$/.anchorsMatchLineEndings()

    /// The `akit` calls in one shell command and how they ended. A failed command counts against
    /// `akit` only when its output has an `akit` error line, or when it is one `akit` call alone.
    static func akitCalls(in command: String, output: String, failed: Bool, time: Date, harness: String, session: String?,
                          project: String?, ms: Int?) -> [SessionCall] {
        let found = command.matches(of: invocation).map { $0.1.split(whereSeparator: \.isWhitespace).map(String.init) }
        guard !found.isEmpty else { return [] }
        let error = output.matches(of: errorLine).last.map { String($0.0) }
        let alone = command.trimmingCharacters(in: .whitespacesAndNewlines).wholeMatch(of: aloneCall) != nil
        let akitFailed = failed && (error != nil || alone)
        // @NOTE: A shell line's failure is put on its last `akit` call: the output doesn't say which call failed.
        return found.enumerated().map { index, arguments in
            let isLast = index == found.count - 1
            return SessionCall(time: time, harness: harness, session: session, project: project, arguments: arguments,
                               failed: akitFailed && isLast, error: akitFailed && isLast ? error : nil, ms: found.count == 1 ? ms : nil)
        }
    }
}

/// One `write` on a file opened with O_APPEND (mode 600): lines of parallel writers never interleave.
enum AppendOnly {
    static func write(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let descriptor = open(url.path, O_WRONLY | O_APPEND | O_CREAT | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { throw LabStore.Failure(message: "Can't open \(url.path).") }
        defer { close(descriptor) }
        let written = data.withUnsafeBytes { Darwin.write(descriptor, $0.baseAddress, $0.count) }
        guard written == data.count else { throw LabStore.Failure(message: "Couldn't write to \(url.path).") }
    }
}
