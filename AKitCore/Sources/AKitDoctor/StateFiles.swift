import AKitFoundation
import Foundation

/// The files of AKit's state that `akit doctor` reads (machine-setup.md, "State checks",
/// SC1): only those whose loss keeps AKit from working, the person's settings and the project
/// records. Their readers skip or refuse a file that doesn't parse, so a project or a setting
/// quietly disappears, or a feature stops; the doctor names the file instead. It only checks
/// that a file parses, with the parser the readers use, and never shows what is in it.
public enum StateFiles {
    /// A file of AKit's state that doesn't parse.
    public struct Problem: Equatable, Sendable {
        public enum Kind: Equatable, Sendable {
            /// Not JSON: the parser's reason.
            case notJSON(String)
            /// JSON Lines with lines that aren't JSON.
            case badLines(Int, of: Int)
        }

        public let file: URL
        public let kind: Kind
    }

    public struct Result: Equatable, Sendable {
        /// The files read.
        public let checked: Int
        public let problems: [Problem]
    }

    /// JSON files under `~/.akit`. Caches, dismissals, chats and Lab runs are left out: losing
    /// one doesn't stop anything.
    static let jsonFiles = [
        "skills-lock.json", "harnesses.json", "mcp-off.json", "insights.json", "corrections/state.json",
        "local/backup.json", "local/knowledge/focus.json", "lab/settings.json",
    ]

    /// The send log under `~/.akit`: a line that doesn't parse isn't counted against the monthly limit.
    static let sendLog = "lab/analysis/sends.jsonl"

    /// The project records' files (`<id>/answers.json`, `<id>/lock.json`).
    static let recordNames: Set<String> = ["answers.json", "lock.json"]

    /// A file larger than this isn't read.
    static let limit = 64 << 20

    /// The files above, and each project's records under `projectRecords` (the project store's
    /// folder, in the brain or on this Mac only).
    public static func check(home: URL, projectRecords: URL) -> Result {
        let akit = home.appending(path: ".akit", directoryHint: .isDirectory)
        let json = (jsonFiles.map { akit.appending(path: $0) } + records(in: projectRecords)).filter(FileWalk.isRegularFile).compactMap(read)
        let lines = [akit.appending(path: sendLog)].filter(FileWalk.isRegularFile).compactMap(read)
        return Result(checked: json.count + lines.count,
                      problems: json.compactMap { jsonProblem($0.file, $0.data) } + lines.compactMap { lineProblem($0.file, $0.data) })
    }

    /// Every `answers.json` and `lock.json` below the project records; a project id has slashes,
    /// so the walk goes all the way down. Paths stay under `folder` as given (an enumerator would
    /// resolve `/var` to `/private/var`).
    static func records(in folder: URL) -> [URL] {
        let paths = (try? FileManager.default.subpathsOfDirectory(atPath: folder.path)) ?? []
        return paths.filter(isRecord).sorted().map { folder.appending(path: $0) }
    }

    /// `a/b/answers.json`, with no hidden folder on the way.
    static func isRecord(_ path: String) -> Bool {
        let parts = path.split(separator: "/")
        return parts.last.map { recordNames.contains(String($0)) } == true && !parts.contains { $0.hasPrefix(".") }
    }

    /// A file with what is in it; nil when it can't be read or is over `limit`.
    static func read(_ file: URL) -> (file: URL, data: Data)? {
        guard let data = FileWalk.head(of: file, limit: limit + 1), data.count <= limit else { return nil }
        return (file, data)
    }

    /// Decodes nothing, so `JSONDecoder` only parses: what the readers' decoders accept passes.
    private struct Parses: Decodable {
        init(from decoder: any Decoder) throws {}
    }

    /// Why `data` isn't JSON to the readers' parser; nil when it is.
    static func parseError(_ data: Data) -> String? {
        do {
            _ = try JSONDecoder().decode(Parses.self, from: data)
            return nil
        } catch {
            // The parser's own words, like "Unexpected end of file around line 3, column 1.".
            guard case DecodingError.dataCorrupted(let context) = error, let underlying = context.underlyingError else {
                return error.localizedDescription
            }
            return (underlying as NSError).userInfo[NSDebugDescriptionErrorKey] as? String ?? context.debugDescription
        }
    }

    static func jsonProblem(_ file: URL, _ data: Data) -> Problem? {
        parseError(data).map { Problem(file: file, kind: .notJSON($0)) }
    }

    /// Lines as `SendLog.records` splits them: empty lines don't count, and neither does a last
    /// line without its newline (a send may be writing it right now).
    static func lineProblem(_ file: URL, _ data: Data) -> Problem? {
        var lines = data.split(separator: 0x0A)
        if data.last != 0x0A, !lines.isEmpty { lines.removeLast() }
        let bad = lines.filter { parseError(Data($0)) != nil }.count
        return bad == 0 ? nil : Problem(file: file, kind: .badLines(bad, of: lines.count))
    }
}
