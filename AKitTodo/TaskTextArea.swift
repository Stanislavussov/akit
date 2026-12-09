import AKitKnowledge
import AppKit
import SwiftUI

/// A task's text in several lines, AKit Todo's new-task field and a task's edit (NB12): the first
/// line is the task, the lines after it its note. Return is done, ⇧Return starts a new line; it
/// grows to 8 lines, then scrolls. ⌘V or a drop of an image hands the image over (`onImage`); of a
/// text file (json, js, md, txt …) puts its text in, code as a fenced block of its language; of
/// copied JSON puts it in as a json block.
struct TaskTextArea: NSViewRepresentable {
    @Binding var text: String
    @Binding var height: CGFloat
    var placeholder: String
    /// Raised to take the keys; it takes them when it appears too.
    var focus = 0
    var onSubmit: () -> Void
    /// Esc; nil: Esc hides the window.
    var onCancel: (() -> Void)?
    var onImage: (Data, String) -> Void
    var onProblem: (String) -> Void

    static let maxLines: CGFloat = 8

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let textView = PastingTextView(usingTextLayoutManager: false)
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.font = .systemFont(ofSize: NSFont.systemFontSize)
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 2, height: 4)
        // Pasted code keeps its quotes and dashes.
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.string = text
        textView.onWidth = { [weak coordinator = context.coordinator] in coordinator?.measure() }
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.documentView = textView
        context.coordinator.textView = textView
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        guard let textView = coordinator.textView else { return }
        textView.placeholder = placeholder
        textView.onImage = onImage
        textView.onProblem = onProblem
        if textView.string != text {
            textView.string = text
            coordinator.measure()
        }
        if coordinator.focus != focus {
            coordinator.focus = focus
            Task { @MainActor in textView.window?.makeFirstResponder(textView) }
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: TaskTextArea
        weak var textView: PastingTextView?
        var focus: Int?

        init(_ parent: TaskTextArea) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let textView else { return }
            parent.text = textView.string
            measure()
        }

        func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.insertNewline(_:)):
                if NSApp.currentEvent?.modifierFlags.contains(.shift) == true {
                    textView.insertNewlineIgnoringFieldEditor(nil)
                } else {
                    parent.onSubmit()
                }
                return true
            case #selector(NSResponder.cancelOperation(_:)):
                if let cancel = parent.onCancel { cancel() } else { textView.window?.cancelOperation(nil) }
                return true
            default:
                return false
            }
        }

        /// The height of its lines, one to `maxLines`.
        func measure() {
            guard let textView, let container = textView.textContainer, let layout = textView.layoutManager else { return }
            layout.ensureLayout(for: container)
            let line = layout.defaultLineHeight(for: textView.font ?? .systemFont(ofSize: NSFont.systemFontSize))
            let inset = textView.textContainerInset.height * 2
            let height = (min(max(line, layout.usedRect(for: container).height), line * TaskTextArea.maxLines) + inset).rounded(.up)
            // Not within SwiftUI's update of the view.
            Task { @MainActor [self] in
                if parent.height != height { parent.height = height }
            }
        }
    }
}

/// The text view of `TaskTextArea`: its placeholder, and what ⌘V and a drop bring.
final class PastingTextView: NSTextView {
    var placeholder = "" {
        didSet {
            guard placeholder != oldValue else { return }
            setAccessibilityPlaceholderValue(placeholder)
            needsDisplay = true
        }
    }
    var onImage: ((Data, String) -> Void)?
    var onProblem: ((String) -> Void)?
    var onWidth: (() -> Void)?

    override func setFrameSize(_ size: NSSize) {
        let changed = size.width != frame.width
        super.setFrameSize(size)
        if changed { onWidth?() }
    }

    override func didChangeText() {
        super.didChangeText()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard string.isEmpty, !placeholder.isEmpty else { return }
        let x = textContainerInset.width + (textContainer?.lineFragmentPadding ?? 0)
        placeholder.draw(at: NSPoint(x: x, y: textContainerInset.height), withAttributes: [
            .font: font ?? .systemFont(ofSize: NSFont.systemFontSize),
            .foregroundColor: NSColor.placeholderTextColor,
        ])
    }

    override func paste(_ sender: Any?) {
        if !take(NSPasteboard.general) { super.paste(sender) }
    }

    override var acceptableDragTypes: [NSPasteboard.PasteboardType] { super.acceptableDragTypes + [.fileURL, .png, .tiff] }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        Pasted.isFileOrImage(sender.draggingPasteboard) ? .copy : super.draggingEntered(sender)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        Pasted.isFileOrImage(sender.draggingPasteboard) ? .copy : super.draggingUpdated(sender)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        take(sender.draggingPasteboard) || super.performDragOperation(sender)
    }

    /// Files, an image or JSON from `board`; false: plain text, for the text view itself.
    @discardableResult
    func take(_ board: NSPasteboard) -> Bool {
        let files = Pasted.files(board)
        if !files.isEmpty {
            for file in files { take(file) }
            return true
        }
        if let image = Pasted.image(board, besideText: false) {
            onImage?(image.data, image.ext)
            return true
        }
        if let string = board.string(forType: .string), let json = Pasted.jsonBlock(string) {
            insertBlock(json, title: nil)
            return true
        }
        return false
    }

    private func take(_ file: URL) {
        do throws(KnowledgeBase.Failure) {
            switch try Pasted.file(file) {
            case .image(let data, let ext): onImage?(data, ext)
            case .text(let block): insertBlock(block, title: file.lastPathComponent)
            }
        } catch {
            onProblem?(error.message)
        }
    }

    /// A block of lines after the first line, which is the task's: in an empty field the file's
    /// name is the task (or the first line stays empty to type it); on the first line it goes
    /// after it; further down, at the cursor on a line of its own.
    private func insertBlock(_ block: String, title: String?) {
        let text = string as NSString
        let firstLineEnd = text.range(of: "\n").location
        let cursor = selectedRange().location
        if text.length == 0 {
            let head = title ?? ""
            insertText(head + "\n" + block, replacementRange: NSRange(location: 0, length: 0))
            setSelectedRange(NSRange(location: (head as NSString).length, length: 0))
        } else if firstLineEnd == NSNotFound || cursor <= firstLineEnd {
            let at = firstLineEnd == NSNotFound ? text.length : firstLineEnd
            insertText("\n" + block, replacementRange: NSRange(location: at, length: 0))
        } else {
            let fresh = text.character(at: cursor - 1) == 0x0A
            insertText((fresh ? "" : "\n") + block, replacementRange: selectedRange())
        }
    }
}

/// What a paste or a drop brings to AKit Todo: images go to `notebook/assets/` (NB5), text files and
/// JSON become text, code as a fenced block.
enum Pasted {
    enum File {
        case image(Data, String)
        case text(String)
    }

    /// The most text a file may put into a task.
    static let maxTextBytes = 200 * 1024

    /// The files on `board`.
    static func files(_ board: NSPasteboard) -> [URL] {
        (board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
    }

    static func isFileOrImage(_ board: NSPasteboard) -> Bool {
        !files(board).isEmpty || board.availableType(from: [.png, .tiff]) != nil
    }

    /// The image on `board` as PNG (a screenshot, a copied picture). With text beside it (a copied
    /// part of a page) it is the text's unless `besideText`, but a lone link beside it (Copy Image
    /// in a browser) doesn't count.
    static func image(_ board: NSPasteboard, besideText: Bool) -> (data: Data, ext: String)? {
        guard board.availableType(from: [.png, .tiff]) != nil else { return nil }
        if !besideText, let string = board.string(forType: .string), !(string.hasPrefix("http") && !string.contains(where: \.isWhitespace)) {
            return nil
        }
        if let png = board.data(forType: .png) { return (png, "png") }
        guard let tiff = board.data(forType: .tiff), let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else {
            return nil
        }
        return (png, "png")
    }

    /// An image file's bytes, or a text file's text (Markdown and plain text as they are, other text
    /// as a fenced block of its extension); throws for any other file.
    static func file(_ url: URL) throws(KnowledgeBase.Failure) -> File {
        let ext = url.pathExtension.lowercased()
        if KnowledgeNotebook.assetExtensions.contains(ext) {
            guard let data = try? Data(contentsOf: url) else { throw KnowledgeBase.Failure(message: "Couldn't read \(url.lastPathComponent).") }
            return .image(data, ext)
        }
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard size <= maxTextBytes, let data = try? Data(contentsOf: url) else {
            throw KnowledgeBase.Failure(message: "\(url.lastPathComponent) is too big to paste as text: \(maxTextBytes / 1024) KB at most.")
        }
        guard !data.contains(0), let text = String(data: data, encoding: .utf8) else {
            throw KnowledgeBase.Failure(message: "AKit Todo takes images and text files (json, js, md, txt …): \(url.lastPathComponent) is neither.")
        }
        let body = text.trimmingCharacters(in: .newlines)
        return .text(["md", "markdown", "txt", "text", ""].contains(ext) ? body : fenced(body, language: ext))
    }

    /// Copied JSON of more than a short line, as a json block; nil for other text.
    static func jsonBlock(_ string: String) -> String? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first, "{[".contains(first), trimmed.contains("\n") || trimmed.count > 60,
              (try? JSONSerialization.jsonObject(with: Data(trimmed.utf8))) != nil else { return nil }
        return fenced(trimmed, language: "json")
    }

    /// `text` in a fence longer than any backtick run in it.
    static func fenced(_ text: String, language: String) -> String {
        var fence = "```"
        while text.contains(fence) { fence += "`" }
        return "\(fence)\(language)\n\(text)\n\(fence)"
    }
}
