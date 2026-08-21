//
//  StatusItemController.swift
//  pomodoro-task
//

import AppKit
import Observation

/// Owns the Menu Bar Item: a read-only indicator of the current Session and
/// countdown. It has no menu of its own — clicking it toggles the Floating
/// Panel (ADR 0002).
@MainActor
final class StatusItemController: NSObject {
    /// Invoked when the user clicks the Menu Bar Item.
    var onClick: (() -> Void)?

    private let statusItem: NSStatusItem
    private let manager: TimerManager

    init(manager: TimerManager) {
        self.manager = manager
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusItemClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            // Fixed digit widths stop the menu bar shifting on every tick.
            button.font = NSFont.monospacedDigitSystemFont(
                ofSize: NSFont.systemFontSize,
                weight: .regular
            )
        }

        renderAndObserve()
    }

    /// Renders the current state, then re-arms on the next change.
    ///
    /// `withObservationTracking` fires `onChange` exactly once, immediately
    /// *before* the value changes, so the redraw is deferred to the next runloop
    /// pass (where the new value is readable) and tracking is re-established
    /// from scratch each time.
    private func renderAndObserve() {
        withObservationTracking {
            render()
        } onChange: { [weak self] in
            guard let self else { return }
            Task { @MainActor in self.renderAndObserve() }
        }
    }

    /// Sets the button's plain title rather than hosting a SwiftUI view.
    ///
    /// An `NSHostingView` pinned inside the status bar button deadlocks Auto
    /// Layout: the button's width comes from `statusItem.length` while the
    /// pinned constraints try to derive it from the hosting view, so SwiftUI's
    /// frame updates and the constraint engine retrigger each other until the
    /// stack overflows. `NSStatusBarButton` sizes a plain title natively, and a
    /// read-only line of text gains nothing from SwiftUI.
    private func render() {
        statusItem.button?.title = "\(manager.currentSession.emoji) \(manager.formattedTime)"
    }

    @objc private func statusItemClicked() {
        onClick?()
    }
}
