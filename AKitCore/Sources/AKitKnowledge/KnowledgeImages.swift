import AKitFoundation
import Foundation

/// Images of a note (K47): files in an `assets/` folder beside the note, linked from its text as
/// `![caption](assets/name.png)`, the way the notebook keeps its images (NB5) and Obsidian shows
/// them. An agent brings them with a note proposal (`akit kb propose --note … --attach FILE`): they
/// wait in `inbox/<id>.assets/` beside the proposal, never committed or indexed, and Accept copies
/// them into the note's `assets/` in the note's commit. Search, `kb show` and the agent card read
/// only the text; the read view draws the pictures.
public enum KnowledgeImages {
    /// The folder beside a note that holds its images; never a group of the area.
    public static let folderName = "assets"
    /// The largest image a proposal may bring, as for a pasted one in the notebook.
    public static let maxBytes = KnowledgeNotebook.maxAssetBytes
    /// All images of one proposal together.
    public static let maxTotalBytes = 100 * 1024 * 1024
    public static let extensions = KnowledgeNotebook.assetExtensions

    /// A name an image keeps in `assets/`: letters, digits, `.`, `_` and `-` (so a Markdown link
    /// needs no escaping), not hidden, with an image extension.
    public static func validName(_ name: String) -> Bool {
        let ext = (name as NSString).pathExtension.lowercased()
        return name.count <= 200 && name.wholeMatch(of: /[A-Za-z0-9][A-Za-z0-9._-]*/) != nil && extensions.contains(ext)
    }

    /// The targets of the Markdown images in `text` (`![caption](target "title")`, `<target>` too),
    /// in order, outside code fences.
    public static func links(in text: String) -> [String] {
        var links: [String] = []
        var fence: String?
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let open = fence {
                if trimmed.hasPrefix(open) { fence = nil }
                continue
            }
            if trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~") {
                fence = String(trimmed.prefix { $0 == "`" || $0 == "~" })
                continue
            }
            links += line.matches(of: imagePattern).map { String($0.output.2) }
        }
        return links
    }

    /// A line that is one image and nothing else: its caption and target.
    public static func line(_ line: String) -> (caption: String, link: String)? {
        guard let match = line.trimmingCharacters(in: .whitespaces).wholeMatch(of: imagePattern) else { return nil }
        return (String(match.output.1), String(match.output.2))
    }

    /// `assets/x.png` → `x.png`; nil for any other target.
    public static func assetName(_ link: String) -> String? {
        let prefix = folderName + "/"
        guard link.hasPrefix(prefix), link.count > prefix.count else { return nil }
        return String(link.dropFirst(prefix.count))
    }

    static var imagePattern: Regex<(Substring, Substring, Substring)> { /!\[([^\]\n]*)\]\(\s*<?([^\s<>()]+)>?(?:\s+"[^"\n]*")?\s*\)/ }
}

extension KnowledgeInbox {
    /// One image a note proposal brings: its name in the note's `assets/` and its bytes.
    public struct Image: Sendable, Equatable {
        public let name: String
        public let data: Data

        public init(name: String, data: Data) {
            (self.name, self.data) = (name, data)
        }
    }

    /// What Accept writes for one image of the proposal.
    public struct PlannedImage: Sendable, Equatable, Encodable {
        public let name: String
        /// Base-relative: `areas/<the note's folder>/assets/<name>`.
        public let path: String
        public let bytes: Int
        /// SHA-256 of the bytes, checked again on Accept.
        public let hash: String
        /// false: the note's `assets/` has this file with these bytes already; Accept leaves it.
        public let new: Bool
    }

    /// The images beside a note proposal: `inbox/<id>.assets/`.
    public static func imagesPath(of id: String) -> String { "inbox/\(id).\(KnowledgeImages.folderName)" }
}

extension KnowledgeBase {
    /// The base-relative folder of a note's images: `areas/<the note's folder>/assets`.
    public func imagesPath(ofNote id: String) -> String {
        ((notePath(id) as NSString).deletingLastPathComponent as NSString).appendingPathComponent(KnowledgeImages.folderName)
    }

    /// The file a note's image link names, relative to the note (`assets/x.png`), or nil: a web
    /// or absolute link, a `..`, a file that isn't an image, or one outside `areas/` (also through
    /// a symbolic link).
    public func image(_ link: String, note: String) -> URL? {
        let link = link.removingPercentEncoding ?? link
        let parts = link.split(separator: "/", omittingEmptySubsequences: false)
        guard !link.hasPrefix("/"), !link.contains(":"), parts.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." }) else { return nil }
        let file = parts.reduce(noteFile(note).deletingLastPathComponent()) { $0.appending(path: String($1)) }.standardizedFileURL
        guard KnowledgeImages.extensions.contains(file.pathExtension.lowercased()), FileWalk.isRegularFile(file),
              Self.isWithin(file, areasFolder) else { return nil }
        return file
    }

    /// The images waiting beside the proposal `id` (`inbox/<id>.assets/`), by name; hidden files,
    /// folders and symbolic links that lead out of the folder left out.
    public func images(ofProposal id: String) -> [KnowledgeInbox.Image] {
        let folder = root.appending(path: KnowledgeInbox.imagesPath(of: id), directoryHint: .isDirectory)
        return FileWalk.children(of: folder).filter { FileWalk.isRegularFile($0) && FileWalk.isInside($0, folder) }
            .compactMap { file in (try? Data(contentsOf: file)).map { KnowledgeInbox.Image(name: Self.nfc(file.lastPathComponent), data: $0) } }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// The `images` check of a note proposal; nil when it neither brings images nor links one in
    /// `assets/`. Fails for a bad name or size, a link to an image that is neither brought nor in
    /// the note's `assets/`, an image no link shows, and a name the note's `assets/` has with other bytes.
    func imagesCheck(_ proposal: Proposal, note: String, images: [KnowledgeInbox.Image]) -> KnowledgeInbox.Check? {
        let linked = KnowledgeImages.links(in: proposal.body).compactMap(KnowledgeImages.assetName)
        guard !images.isEmpty || !linked.isEmpty else { return nil }
        let folderPath = imagesPath(ofNote: note)
        let folder = root.appending(path: folderPath, directoryHint: .isDirectory)
        let brought = Set(images.map(\.name))
        func list(_ names: [String]) -> String { names.joined(separator: ", ") }
        var problems: [String] = []
        let badNames = images.map(\.name).filter { !KnowledgeImages.validName($0) }
        if !badNames.isEmpty {
            problems.append("Rename \(list(badNames)): an image's name is letters, digits, . _ - and one of \(KnowledgeImages.extensions.sorted().joined(separator: ", ")).")
        }
        let twice = Dictionary(grouping: images.map(\.name), by: \.self).filter { $0.value.count > 1 }.keys.sorted()
        if !twice.isEmpty { problems.append("\(list(twice)) is brought more than once; give each image its own name.") }
        let large = images.filter { $0.data.isEmpty || $0.data.count > KnowledgeImages.maxBytes }.map(\.name)
        if !large.isEmpty { problems.append("\(list(large)): an image has 1 byte to \(KnowledgeImages.maxBytes >> 20) MB.") }
        if images.reduce(0, { $0 + $1.data.count }) > KnowledgeImages.maxTotalBytes {
            problems.append("The images have more than \(KnowledgeImages.maxTotalBytes >> 20) MB together; propose fewer at a time.")
        }
        var missing: [String] = []
        for name in linked where !brought.contains(name) && !FileWalk.isRegularFile(folder.appending(path: name)) && !missing.contains(name) {
            missing.append(name)
        }
        if !missing.isEmpty {
            problems.append("\(list(missing.map { "assets/\($0)" })) is neither brought (--attach FILE) nor in \(folderPath)/.")
        }
        let unlinked = images.map(\.name).filter { !linked.contains($0) }
        if !unlinked.isEmpty { problems.append("No ![caption](assets/NAME) link shows \(list(unlinked)).") }
        let clashing = images.filter { image in
            (try? Data(contentsOf: folder.appending(path: image.name))).map { $0 != image.data } ?? false
        }.map(\.name)
        if !clashing.isEmpty { problems.append("\(folderPath)/ has \(list(clashing)) with other bytes already; give the image another name.") }
        guard problems.isEmpty else { return .init(name: "images", status: .failed, message: problems.joined(separator: " ")) }
        return .init(name: "images", status: .passed,
                     message: images.isEmpty ? nil : "\(images.count) image\(images.count == 1 ? "" : "s") for \(folderPath)/, written on Accept.")
    }

    /// What Accept writes for each image: its place in the note's `assets/`, new unless the same
    /// bytes are there already.
    func plannedImages(_ images: [KnowledgeInbox.Image], note: String) -> [KnowledgeInbox.PlannedImage] {
        let folderPath = imagesPath(ofNote: note)
        return images.map { image in
            let path = folderPath + "/" + image.name
            let existing = try? Data(contentsOf: root.appending(path: path))
            return .init(name: image.name, path: path, bytes: image.data.count, hash: KnowledgeWrite.hash(image.data), new: existing != image.data)
        }
    }
}
