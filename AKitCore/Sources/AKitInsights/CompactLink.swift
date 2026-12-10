import AKitFoundation
import Darwin
import Foundation

/// `akit compact-save --harness claude|pi` and `akit compact-note --harness claude`: after a harness
/// compacts a session, the agent keeps a way back to what the summary left out. The session log keeps
/// every entry across compactions (Claude Code starts each with a `compact_boundary` line, Pi writes a
/// `compaction` entry), so a note for the agent names the log and where its summarized part ends, and
/// `COMPACT.md` keeps the latest summary with the session's other artifacts:
/// `<checkout top>/.pi/plans/<session id>-compact/`, or `~/.pi/plans/…` outside git. A Pi session that
/// continues another (a handoff, `/fork`) names its parent's log in its header; the note names that
/// chain too, so a fresh window links back to every earlier session, newest first.
/// - `compact-save` (Claude's PostCompact hook, the Pi extension's `session_compact`) writes the file,
///   then prints the note; exit 1 with the reason on stderr when it can't, so the harness warns once.
/// - `compact-note` (Claude's SessionStart hook with source `compact`, which may run before
///   PostCompact) prints the note only.
/// Starts no process. The summary is kept as the harness wrote it, like the log it comes from.
public enum CompactLink {
    public static let fileName = "COMPACT.md"
    /// The work name in the folder's name: one folder per session, rewritten by each compaction.
    static let slug = "compact"
    /// What keeps the artifacts out of commits, as the session-artifacts helper writes it.
    static let excludeLine = "/.pi/plans/"
    /// How many earlier sessions the chain follows; a longer one ends there.
    static let maxParents = 20
    /// Claude Code's field on the line that starts a compaction. Inside a message's text its quotes
    /// are escaped, so only those lines match.
    static let claudeBoundary = Data(#""subtype":"compact_boundary""#.utf8)

    public struct Failure: Error, LocalizedError {
        public let message: String
        public var errorDescription: String? { message }
    }

    enum Harness: String {
        case claude, pi

        var title: String { self == .claude ? "Claude Code" : "Pi" }
    }

    /// The hook input: Claude's PostCompact or SessionStart JSON, or what the Pi extension sends.
    struct Input {
        let harness: Harness
        let sessionID: String
        let cwd: String?
        let transcript: String?
        let summary: String?
        /// Claude `manual`/`auto`; Pi `manual`/`threshold`/`overflow`.
        let trigger: String?
        /// Pi: the compaction entry and the first entry it kept.
        let compactionID: String?
        let firstKeptID: String?
    }

    /// Where the summarized part of the log ends, read from the log when the summary is saved.
    enum Position: Equatable {
        /// Claude Code: the log's lines then, and the compactions before this one.
        case claude(lines: Int, compactions: Int)
        /// Pi: the lines of the first kept entry and of the compaction entry, nil when not found.
        case pi(firstKept: Int?, compaction: Int?)
    }

    /// The `akit` binary's entry for `compact-save` (`save`) and `compact-note`: 0 with the note on
    /// stdout, else 1 with the reason on stderr.
    public static func main(save: Bool, arguments: [String]) -> Int32 {
        // A summary is tens of kilobytes; the limit only bounds a runaway input.
        let input = isatty(0) != 0 ? Data() : RecordSession.readStandardInput(limit: 16 << 20)
        do {
            print(try run(save: save, arguments: arguments, stdin: input, env: .current))
            return 0
        } catch {
            FileHandle.standardError.write(Data("akit \(save ? "compact-save" : "compact-note"): \(error.message)\n".utf8))
            return 1
        }
    }

    /// Saves the summary (`save`) and returns the note for the agent.
    public static func run(save: Bool, arguments: [String], stdin: Data, env: HarnessEnvironment,
                           now: Date = Date()) throws(Failure) -> String {
        let input = try input(arguments: arguments, stdin: stdin)
        let folder = folder(sessionID: input.sessionID, cwd: input.cwd, home: env.homeDirectory)
        let file = folder.url.appending(path: fileName)
        let parents = input.transcript.map(parentLogs) ?? []
        guard save else { return note(input, file: file, position: nil, parents: parents) }
        let position = input.transcript.flatMap { position(of: input, in: $0) }
        try write(document(input, position: position, parents: parents, now: now), to: file, checkout: folder.checkout)
        return note(input, file: file, position: position, parents: parents)
    }

    static func input(arguments: [String], stdin: Data) throws(Failure) -> Input {
        guard arguments.count == 2, arguments[0] == "--harness", let harness = Harness(rawValue: arguments[1]) else {
            throw Failure(message: "use --harness claude or --harness pi, with the hook input on stdin")
        }
        guard let json = (try? JSONSerialization.jsonObject(with: stdin)) as? [String: Any] else {
            throw Failure(message: "no hook input on stdin")
        }
        func text(_ key: String) -> String? {
            (json[key] as? String).flatMap { $0.isEmpty ? nil : $0 }
        }
        // It names a folder: no separators, no dot files, no `..`.
        guard let session = text("session_id"), session.count <= 128, session.first != ".",
              session.unicodeScalars.allSatisfy({ CharacterSet.alphanumerics.contains($0) || "-_.".unicodeScalars.contains($0) })
        else { throw Failure(message: "no usable session_id on stdin") }
        return Input(harness: harness, sessionID: session, cwd: text("cwd"), transcript: text("transcript_path"),
                     summary: text("compact_summary"), trigger: text("trigger"),
                     compactionID: text("compaction_id"), firstKeptID: text("first_kept_entry_id"))
    }

    /// `<checkout top>/.pi/plans/<session id>-compact`, the checkout's own top in a worktree;
    /// `<home>/.pi/plans/…` outside git or without an absolute cwd.
    static func folder(sessionID: String, cwd: String?, home: URL) -> (url: URL, checkout: GitCheckout?) {
        let checkout = cwd.flatMap { $0.hasPrefix("/") ? GitCheckout.containing(URL(filePath: $0, directoryHint: .isDirectory)) : nil }
        let root = checkout?.folder ?? home
        return (root.appending(path: ".pi/plans/\(sessionID)-\(slug)", directoryHint: .isDirectory), checkout)
    }

    // MARK: - The log

    /// Where the summarized part ends; nil when the log can't be read.
    static func position(of input: Input, in transcript: String) -> Position? {
        switch input.harness {
        case .claude:
            var compactions = 0
            let lines = eachLine(of: transcript) { line, _ in
                if line.firstRange(of: claudeBoundary) != nil { compactions += 1 }
            }
            return lines.map { .claude(lines: $0, compactions: compactions) }
        case .pi:
            var firstKept: Int?
            var compaction: Int?
            let read = eachLine(of: transcript) { line, number in
                if let id = input.firstKeptID, firstKept == nil, isEntry(line, id: id) { firstKept = number }
                if let id = input.compactionID, compaction == nil, isEntry(line, id: id) { compaction = number }
            }
            return read.map { _ in .pi(firstKept: firstKept, compaction: compaction) }
        }
    }

    /// The logs of the sessions this one continues, newest first: each Pi log's first line, its
    /// header, names its parent's log (`parentSession`). Claude Code's logs have no such header.
    static func parentLogs(of transcript: String) -> [String] {
        var parents: [String] = []
        var current = transcript
        while parents.count < maxParents, let parent = parentLog(of: current),
              parent != transcript, !parents.contains(parent) {
            parents.append(parent)
            current = parent
        }
        return parents
    }

    /// The `parentSession` of a Pi log's header line; nil without one.
    static func parentLog(of path: String) -> String? {
        guard let handle = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? handle.close() }
        guard let head = try? handle.read(upToCount: 64 << 10),
              let header = head.split(separator: UInt8(ascii: "\n"), maxSplits: 1).first,
              let json = (try? JSONSerialization.jsonObject(with: Data(header))) as? [String: Any],
              json["type"] as? String == "session" else { return nil }
        return (json["parentSession"] as? String).flatMap { $0.isEmpty ? nil : $0 }
    }

    /// A Pi log line whose entry has this id; the text search only spares parsing every line.
    static func isEntry(_ line: Data, id: String) -> Bool {
        guard line.firstRange(of: Data("\"id\":\"\(id)\"".utf8)) != nil else { return false }
        return ((try? JSONSerialization.jsonObject(with: line)) as? [String: Any])?["id"] as? String == id
    }

    /// Calls `visit` with each line of the file (without its newline) and its number from 1, and
    /// returns how many lines there are; nil when the file can't be read.
    static func eachLine(of path: String, _ visit: (Data, Int) -> Void) -> Int? {
        guard let handle = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? handle.close() }
        var pending = Data()
        var number = 0
        while let chunk = try? handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            pending.append(chunk)
            var start = pending.startIndex
            while let end = pending[start...].firstIndex(of: UInt8(ascii: "\n")) {
                number += 1
                visit(pending[start..<end], number)
                start = pending.index(after: end)
            }
            pending = Data(pending[start...])
        }
        if !pending.isEmpty {
            number += 1
            visit(pending, number)
        }
        return number
    }

    // MARK: - The file

    static func document(_ input: Input, position: Position?, parents: [String], now: Date) throws(Failure) -> String {
        guard let summary = input.summary?.trimmingCharacters(in: .whitespacesAndNewlines), !summary.isEmpty else {
            throw Failure(message: "the harness gave no summary to save")
        }
        let day = Date.ISO8601FormatStyle(timeZone: .current).year().month().day()
        let time = Date.ISO8601FormatStyle(timeZone: .current).year().month().day().dateTimeSeparator(.space).time(includingFractionalSeconds: false)
        var facts = ["- Harness: \(input.harness.title)\(input.trigger.map { " (trigger: \($0))" } ?? ""), saved \(now.formatted(time))"]
        if let transcript = input.transcript {
            facts.append("- Session log: `\(transcript)`")
            facts.append("- Summarized: \(summarized(input, position: position))")
        }
        if !parents.isEmpty {
            facts.append("- Continues the sessions (newest first): \(parents.map { "`\($0)`" }.joined(separator: " ← "))")
        }
        return """
            ---
            kind: compact
            title: Latest compaction summary of session \(input.sessionID)
            sessions: [\(input.sessionID)]
            status: active
            updated: \(now.formatted(day))
            ---

            # Latest compaction summary

            \(facts.joined(separator: "\n"))

            The log keeps every entry, so a detail this summary leaves out can be read there.

            ## Summary

            \(summary)

            """
    }

    /// The summarized part of the log, as the file and the note say it.
    static func summarized(_ input: Input, position: Position?) -> String {
        switch (input.harness, position) {
        case (.claude, .claude(let lines, let compactions)?):
            return "lines 1–\(lines) of the log, everything before its compaction \(compactions + 1)"
                + " (each compaction starts with a line containing \"compact_boundary\")"
        case (.claude, _):
            return "everything before the log's last line containing \"compact_boundary\""
        case (.pi, .pi(let firstKept, let compaction)?):
            let kept = firstKept.map { "before line \($0) (entry `\(input.firstKeptID ?? "")`)" } ?? before(input)
            return "the entries \(kept)\(compaction.map { "; the compaction is line \($0)" } ?? "")"
        case (.pi, _):
            return "the entries \(before(input))"
        }
    }

    static func before(_ input: Input) -> String {
        input.firstKeptID.map { "before entry `\($0)`" } ?? "before the last `compaction` entry"
    }

    /// Writes the file (only the person can read it, like the log), then keeps the folder out of
    /// commits through the checkout's `info/exclude`.
    static func write(_ text: String, to file: URL, checkout: GitCheckout?) throws(Failure) {
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: file, options: .atomic)
            try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        } catch {
            throw Failure(message: "couldn't write \(file.path): \(error.localizedDescription)")
        }
        guard let checkout else { return }
        let exclude = checkout.excludeFile
        let old = (try? String(contentsOf: exclude, encoding: .utf8)) ?? ""
        guard !old.split(whereSeparator: \.isNewline).contains(where: { $0.trimmingCharacters(in: .whitespaces) == excludeLine })
        else { return }
        let separator = old.isEmpty || old.hasSuffix("\n") ? "" : "\n"
        do {
            try fm.createDirectory(at: exclude.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data((old + separator + excludeLine + "\n").utf8).write(to: exclude, options: .atomic)
        } catch {
            throw Failure(message: "saved \(file.path), but couldn't add \(excludeLine) to \(exclude.path) to keep it out of commits: \(error.localizedDescription)")
        }
    }

    // MARK: - The note

    /// What the agent reads after the compaction: the log, its summarized part, the saved summary.
    static func note(_ input: Input, file: URL, position: Position?, parents: [String]) -> String {
        var lines = ["AKit: this session was compacted, and the summary can leave out details. The full session is kept:"]
        if let transcript = input.transcript {
            lines.append("- Session log: \(transcript)")
            lines.append("- Summarized: \(summarized(input, position: position))")
        }
        if !parents.isEmpty {
            lines.append("- Continues the sessions (newest first): \(parents.joined(separator: " ← "))")
        }
        lines.append("- Latest summary saved in: \(file.path)")
        lines.append("Read the log only for a detail the summary lacks.")
        return lines.joined(separator: "\n")
    }
}
