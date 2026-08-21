//
//  FloatingPanel.swift
//  pomodoro-task
//

import AppKit

/// The borderless, floating window that houses every interactive surface in the
/// app (ADR 0002). Owns only window behavior — placement, focus, and dismissal
/// live in `PanelController`.
final class FloatingPanel: NSPanel {
    /// Invoked when the user presses Escape.
    var onCancel: (() -> Void)?

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            // `.nonactivatingPanel` lets the panel take key status even if app
            // activation is refused; `PanelController` still activates the app
            // explicitly so text input works on the first keystroke.
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .floating
        // The panel is summoned by hotkey from whatever app is frontmost, so it
        // must not vanish when ours is no longer active. Dismissal is explicit:
        // Escape or a click outside.
        hidesOnDeactivate = false
        isMovableByWindowBackground = false

        // The SwiftUI root draws its own rounded material background.
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true

        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        animationBehavior = .utilityWindow
    }

    /// Borderless windows refuse key status by default. The panel is
    /// keyboard-first, so it has to accept it.
    override var canBecomeKey: Bool { true }

    /// It is a panel, not a document window — it should never become main.
    override var canBecomeMain: Bool { false }

    /// AppKit routes Escape here.
    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }
}
