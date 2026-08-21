//
//  StatusItemController.swift
//  pomodoro-task
//

import AppKit
import SwiftUI

/// Owns the Menu Bar Item: a read-only indicator of the current Session and
/// countdown. It has no menu of its own — clicking it toggles the Floating
/// Panel (ADR 0002).
@MainActor
final class StatusItemController: NSObject {
    /// Invoked when the user clicks the Menu Bar Item.
    var onClick: (() -> Void)?

    private let statusItem: NSStatusItem

    init(manager: TimerManager) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        guard let button = statusItem.button else { return }

        button.target = self
        button.action = #selector(statusItemClicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])

        // Pinning the hosting view to all four edges lets the SwiftUI label's
        // intrinsic width drive the variable-length status item, so the item
        // resizes with the countdown text instead of clipping it.
        let hostingView = NSHostingView(rootView: StatusItemLabel(manager: manager))
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(hostingView)

        NSLayoutConstraint.activate([
            hostingView.topAnchor.constraint(equalTo: button.topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: button.bottomAnchor),
            hostingView.leadingAnchor.constraint(equalTo: button.leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: button.trailingAnchor),
        ])
    }

    @objc private func statusItemClicked() {
        onClick?()
    }
}

/// The Menu Bar Item's contents. Read-only by design — every control lives in
/// the Floating Panel.
private struct StatusItemLabel: View {
    let manager: TimerManager

    var body: some View {
        Text("\(manager.currentSession.emoji) \(manager.formattedTime)")
            // Fixed digit widths stop the menu bar shifting on every tick.
            .monospacedDigit()
            .font(.system(size: 13))
            .padding(.horizontal, 6)
    }
}
