import AKitFoundation
import Foundation

// Names that carry no text from sessions, for data that leaves the Mac as setup data (Ask
// AKit, `docs/design/ask-akit.md`). An emergent mode's id is a slug of the name a model gave
// it from session notes. Seed modes are named by AKit: their ids stay.

extension Mode {
    /// The seed's own id; for an emergent mode "an emergent failure mode #1a2b": a short hash
    /// of the id, stable and distinct, without its words.
    public var neutralName: String {
        origin.isSeed ? id : "an emergent \(kind.rawValue) mode #\(NeutralName.hash(id))"
    }

    /// The ids that are made from session words (an emergent mode's name slug, kept after a
    /// rename): Ask AKit's backstop never lets them out.
    public static func sessionDerivedIDs(_ modes: [Mode]) -> [String] {
        modes.filter { !$0.origin.isSeed }.map(\.id)
    }
}

enum NeutralName {
    /// The first 4 hex digits of the text's SHA-256.
    static func hash(_ text: String) -> String { String(Checksum.sha256(Data(text.utf8)).prefix(4)) }
}
