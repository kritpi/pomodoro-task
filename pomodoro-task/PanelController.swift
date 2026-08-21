//
//  PanelController.swift
//  pomodoro-task
//

import AppKit
import SwiftUI

/// Shows, hides, places, and focuses the Floating Panel.
///
/// Placement and dismissal follow CONTEXT.md: centered on whichever screen has
/// the mouse cursor, key on open, dismissed by Escape or a click outside.
@MainActor
final class PanelController {
    private static let panelWidth: CGFloat = 420

    private let hostingController: NSHostingController<PanelRootView>
    private var panel: FloatingPanel?
    private var clickOutsideMonitor: Any?

    var isVisible: Bool { panel?.isVisible ?? false }

    init(rootView: PanelRootView) {
        hostingController = NSHostingController(rootView: rootView)
        // Lets SwiftUI drive the window's height as panes change size.
        hostingController.sizingOptions = [.preferredContentSize]
    }

    func toggle() {
        isVisible ? hide() : show()
    }

    func show() {
        let panel = panel ?? makePanel()

        panel.setContentSize(
            NSSize(
                width: Self.panelWidth,
                height: max(hostingController.view.fittingSize.height, 1)
            )
        )
        position(panel)

        // An accessory (LSUIElement) app has to activate explicitly, otherwise
        // the panel appears but keystrokes keep going to the previous app.
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)

        startClickOutsideMonitor()
    }

    func hide() {
        stopClickOutsideMonitor()
        panel?.orderOut(nil)
    }

    private func makePanel() -> FloatingPanel {
        let panel = FloatingPanel(
            contentRect: NSRect(x: 0, y: 0, width: Self.panelWidth, height: 200)
        )
        panel.contentViewController = hostingController
        panel.onCancel = { [weak self] in self?.hide() }
        self.panel = panel
        return panel
    }

    /// Centers horizontally on the screen holding the cursor, sitting slightly
    /// above true center — the Spotlight/Raycast resting position, which reads
    /// better than dead center on tall displays.
    private func position(_ panel: FloatingPanel) {
        guard let screen = screenUnderCursor() else { return }

        let visible = screen.visibleFrame
        let size = panel.frame.size
        let origin = NSPoint(
            x: visible.midX - size.width / 2,
            y: visible.midY - size.height / 2 + visible.height * 0.12
        )

        panel.setFrameOrigin(origin)
    }

    private func screenUnderCursor() -> NSScreen? {
        let cursor = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(cursor) } ?? .main
    }

    /// Global monitors only see events in *other* apps, which is exactly the
    /// "clicked outside" case. Mouse-event monitoring needs no Accessibility
    /// permission, so this works inside the sandbox (unlike keyboard
    /// monitoring — see ADR 0005).
    private func startClickOutsideMonitor() {
        guard clickOutsideMonitor == nil else { return }

        clickOutsideMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            self?.hide()
        }
    }

    private func stopClickOutsideMonitor() {
        if let clickOutsideMonitor {
            NSEvent.removeMonitor(clickOutsideMonitor)
        }
        clickOutsideMonitor = nil
    }
}
