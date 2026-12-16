import AKitFoundation
import AKitModel
import Darwin
import Foundation

/// What an agent files when a command, tool, skill or instruction fails or misleads it
/// (docs/design/agent-reports.md, "Papercuts"): one JSON line each in
/// `~/.akit/local/papercuts.jsonl`, this Mac only, appended in one write and never rewritten.
public enum Papercuts {
    public struct Record: Codable, Sendable, Equatable {
        /// `20261216-103000-ab12`: sorts by time.
        public let id: String
        public let time: Date
        /// `pi` or `claude-code` when the agent's shell said so; nil from a plain terminal.
        public let harness: String?
        public let session: String?
        /// The folder the agent ran `akit` in.
        public let project: String
        public let tried: String
        public let expected: String
        public let got: String
        public let fix: String
        public let tool: String?
        public let skill: String?
        public let command: String?

        /// What the papercut counts under: its skill, else its tool, else its command.
        public var group: String {
            if let skill { return "skill \(skill)" }
            if let tool { return "tool \(tool)" }
            if let command { return "command \(command)" }
            return "other"
        }
    }

    public struct Fields: Sendable {
        public var tried: String
        public var expected: String
        public var got: String
        public var fix: String
        public var tool: String?
        public var skill: String?
        public var command: String?

        public init(tried: String, expected: String, got: String, fix: String, tool: String? = nil, skill: String? = nil, command: String? = nil) {
            self.tried = tried
            self.expected = expected
            self.got = got
            self.fix = fix
            self.tool = tool
            self.skill = skill
            self.command = command
        }
    }

    public struct Group: Sendable, Equatable {
        public let name: String
        /// Oldest first.
        public let records: [Record]
    }

    /// A field longer than this is cut: a papercut names the failure, it doesn't carry the log.
    public static let fieldLimit = 500

    public static func file(env: HarnessEnvironment) -> URL {
        env.homeDirectory.appending(path: ".akit/local/papercuts.jsonl")
    }

    /// The record `akit papercut add` writes: each text on one line, cut to `fieldLimit`, secrets
    /// masked; the harness and session from the variables the agent's shell has (Pi's
    /// `PI_SESSION_ID`, Claude Code's `CLAUDE_CODE_SESSION_ID`).
    public static func record(_ fields: Fields, variables: [String: String], project: URL, now: Date = .now) -> Record {
        let (harness, session) = origin(variables)
        return Record(id: RunSpec.newID(at: now), time: now, harness: harness, session: session, project: project.path,
                      tried: clean(fields.tried), expected: clean(fields.expected), got: clean(fields.got), fix: clean(fields.fix),
                      tool: fields.tool.map(clean), skill: fields.skill.map(clean), command: fields.command.map(clean))
    }

    static func origin(_ variables: [String: String]) -> (harness: String?, session: String?) {
        if let session = variables["PI_SESSION_ID"], !session.isEmpty { return (HarnessID.pi.rawValue, session) }
        if let session = variables["CLAUDE_CODE_SESSION_ID"], !session.isEmpty { return (HarnessID.claudeCode.rawValue, session) }
        return (nil, nil)
    }

    static func clean(_ text: String) -> String {
        let line = SecretFilter.masked(text).replacing(/\s+/, with: " ").trimmingCharacters(in: .whitespaces)
        return line.count > fieldLimit ? String(line.prefix(fieldLimit - 1)) + "…" : line
    }

    /// One `write` on a file opened with O_APPEND, as the send log: papercuts of parallel agents
    /// never interleave.
    public static func append(_ record: Record, env: HarnessEnvironment) throws {
        let url = file(env: env)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var line = try encoder.encode(record)
        line.append(0x0A)
        let descriptor = open(url.path, O_WRONLY | O_APPEND | O_CREAT | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { throw LabStore.Failure(message: "Can't open \(url.path).") }
        defer { close(descriptor) }
        let written = line.withUnsafeBytes { write(descriptor, $0.baseAddress, $0.count) }
        guard written == line.count else { throw LabStore.Failure(message: "Couldn't write to \(url.path).") }
    }

    /// Every papercut, oldest first; a line that doesn't parse is skipped.
    public static func records(env: HarnessEnvironment) -> [Record] {
        guard let data = try? Data(contentsOf: file(env: env)) else { return [] }
        return data.split(separator: 0x0A).compactMap { try? decoder.decode(Record.self, from: Data($0)) }
    }

    /// The papercuts since `since` by group, the largest first.
    public static func groups(_ records: [Record], since: Date) -> [Group] {
        let recent = records.filter { $0.time >= since }
        return Dictionary(grouping: recent, by: \.group)
            .map { Group(name: $0.key, records: $0.value) }
            .sorted { ($0.records.count, $1.name) > ($1.records.count, $0.name) }
    }

    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
