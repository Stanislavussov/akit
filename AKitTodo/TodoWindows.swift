import AppKit
import SwiftUI

/// The Todo window: small, resizable, its size and place kept (`AKitTodo` frame name). Closing it
/// only hides it; Esc does the same. Keep on Top (the pin) holds it above other apps' windows.
final class TodoWindow: NSPanel, NSWindowDelegate {
    private let onHide: () -> Void

    init(model: TodoModel, onHide: @escaping () -> Void) {
        self.onHide = onHide
        super.init(contentRect: NSRect(x: 0, y: 0, width: 340, height: 460),
                   styleMask: [.titled, .closable, .resizable, .fullSizeContentView], backing: .buffered, defer: true)
        title = "Todo"
        titlebarAppearsTransparent = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = false
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        minSize = NSSize(width: 260, height: 200)
        level = model.keepOnTop ? .floating : .normal
        let content = NSHostingView(rootView: TodoView(keepOnTop: { [weak self] on in self?.level = on ? .floating : .normal })
            .environment(model))
        // The view sets the smallest size only: the window keeps the size it was given or dragged to.
        content.sizingOptions = [.minSize]
        contentView = content
        delegate = self
        if !setFrameUsingName("AKitTodo") { center() }
        setFrameAutosaveName("AKitTodo")
    }

    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) { close() }

    func windowWillClose(_ notification: Notification) { onHide() }
}

/// The floating button: a small round button above every app and on every Space that never takes
/// the keys. A click shows or hides the window, a drag moves it (its place kept, `AKitTodoButton`),
/// a right click opens its menu. The system's accent colour, a little faint until the pointer is on it.
final class FloatingButton: NSPanel {
    static let size: CGFloat = 32

    init(toggle: @escaping () -> Void, menu: NSMenu) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: Self.size, height: Self.size),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        canHide = false
        isReleasedWhenClosed = false
        contentView = FloatingButtonView(toggle: toggle, menu: menu)
        // A place saved on a screen that is gone (a display unplugged) is not used.
        if !setFrameUsingName("AKitTodoButton") || !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(frame) }),
           let screen = NSScreen.main?.visibleFrame {
            setFrameOrigin(NSPoint(x: screen.maxX - Self.size - 12, y: screen.midY))
        }
        setFrameAutosaveName("AKitTodoButton")
        orderFrontRegardless()
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class FloatingButtonView: NSView {
    /// Seen on a dark or a light window alike, yet not in the way.
    private static let restingAlpha: CGFloat = 0.85

    private let toggle: () -> Void
    private let menuOnRightClick: NSMenu
    private var start: NSPoint?
    private var dragged = false

    init(toggle: @escaping () -> Void, menu: NSMenu) {
        self.toggle = toggle
        self.menuOnRightClick = menu
        super.init(frame: NSRect(x: 0, y: 0, width: FloatingButton.size, height: FloatingButton.size))
        wantsLayer = true
        layer?.cornerRadius = FloatingButton.size / 2
        // A light ring keeps it apart from a window of the same colour.
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.white.withAlphaComponent(0.5).cgColor
        let image = NSImageView(image: NSImage(systemSymbolName: "checklist", accessibilityDescription: "AKit Todo") ?? NSImage())
        image.symbolConfiguration = .init(pointSize: 15, weight: .semibold)
        image.contentTintColor = .white
        image.frame = bounds.insetBy(dx: 7, dy: 7)
        addSubview(image)
        alphaValue = Self.restingAlpha
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
        // A layer's colour doesn't follow the accent colour chosen in System Settings by itself.
        NotificationCenter.default.addObserver(self, selector: #selector(accentChanged), name: NSColor.systemColorsDidChangeNotification, object: nil)
        setAccessibilityRole(.button)
        setAccessibilityLabel("AKit Todo")
    }

    required init?(coder: NSCoder) { nil }

    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() { layer?.backgroundColor = NSColor.controlAccentColor.cgColor }
    @objc private func accentChanged() { needsDisplay = true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseEntered(with event: NSEvent) { animator().alphaValue = 1 }
    override func mouseExited(with event: NSEvent) { animator().alphaValue = Self.restingAlpha }

    override func mouseDown(with event: NSEvent) {
        start = NSEvent.mouseLocation
        dragged = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start, !dragged, let window else { return }
        let now = NSEvent.mouseLocation
        // A wobble of a click is no drag.
        guard hypot(now.x - start.x, now.y - start.y) > 3 else { return }
        dragged = true
        // The window server moves the button with the pointer from here, as it does a title bar's
        // drag: moved by the app on each event, it lagged a frame or two behind the pointer.
        window.setFrameOrigin(NSPoint(x: window.frame.origin.x + now.x - start.x, y: window.frame.origin.y + now.y - start.y))
        window.performDrag(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        if !dragged { toggle() }
        start = nil
    }

    override func rightMouseDown(with event: NSEvent) {
        NSMenu.popUpContextMenu(menuOnRightClick, with: event, for: self)
    }
}
