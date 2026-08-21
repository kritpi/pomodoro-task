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

    private let rootView: PanelRootView

    /// Built on first `show()`, never at launch.
    ///
    /// An `NSHostingController` that exists outside a window still runs layout
    /// passes, and SwiftUI's geometry updates fight AppKit's autoresizing
    /// constraints with nothing to settle against — the two retrigger each other
    /// until the stack overflows. Creating it only once there is a real window
    /// to measure inside avoids that entirely.
    private var panel: FloatingPanel?
    private var hostingController: NSHostingController<PanelRootView>?

    private var clickOutsideMonitor: Any?

    var isVisible: Bool { panel?.isVisible ?? false }

    init(rootView: PanelRootView) {
        self.rootView = rootView
    }

    func toggle() {
        isVisible ? hide() : show()
    }

    func show() {
        let panel = panel ?? makePanel()

        resizeToFit(panel)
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
        let hostingController = NSHostingController(rootView: rootView)
        let panel = FloatingPanel(
            contentRect: NSRect(x: 0, y: 0, width: Self.panelWidth, height: 200)
        )

        panel.contentViewController = hostingController
        panel.onCancel = { [weak self] in self?.hide() }

        self.hostingController = hostingController
        self.panel = panel
        return panel
    }

    /// Sizes the window to the content once per open.
    ///
    /// Deliberately not `NSHostingController.sizingOptions`, which measures
    /// continuously and feeds the layout loop described above. The panel's width
    /// is fixed and its height only changes between panes, so measuring on
    /// demand is sufficient.
    private func resizeToFit(_ panel: FloatingPanel) {
        guard let hostingController else { return }

        // The panel may already be open with different content (the prompt
        // replacing the timer panes), and SwiftUI has not necessarily laid that
        // out yet. One forced pass before measuring — not the continuous
        // measurement that caused the earlier layout recursion.
        hostingController.view.layoutSubtreeIfNeeded()

        let fitting = hostingController.view.fittingSize
        panel.setContentSize(
            NSSize(
                width: Self.panelWidth,
                height: max(fitting.height, 1)
            )
        )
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
