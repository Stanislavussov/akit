import Foundation

/// Shell commands a Lab agent may not run, by prefix (`make snapshot`): Claude Code gets
/// `Bash(make snapshot:*)` in its one `--disallowedTools` flag, next to the push rule every
/// run has.
public enum DeniedCommands {
    /// Commands an agent must not run in a clone of AKit's own repository: its CLAUDE.md asks
    /// for `make snapshot` after a UI change, and these build, install or start AKit (or
    /// Xcode) from the clone, against the real `~/.akit` (an index migration locks out the
    /// installed app). `open` launches any app, `swift run` the package's `akit` (`swift build`
    /// and `swift test` stay allowed). Every Makefile target that does so is listed (a test
    /// reads the Makefile).
    public static let akit = ["make snapshot", "make run", "make restart", "make install", "make install-cli",
                              "make install-dist", "make screenshots", "make guide-screenshots", "make open", "open", "swift run"]

    /// The denied commands of a run: `akit` in AKit's own repository (it has
    /// `AKitCore/Package.swift`), else none.
    public static func defaults(repo: URL) -> [String] {
        FileManager.default.fileExists(atPath: repo.appending(path: "AKitCore/Package.swift").path) ? akit : []
    }

    /// Claude Code's `--disallowedTools` values for denied commands.
    public static func disallowedTools(_ commands: [String]) -> [String] { commands.map { "Bash(\($0):*)" } }
}
