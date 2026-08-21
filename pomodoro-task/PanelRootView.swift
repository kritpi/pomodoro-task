//
//  PanelRootView.swift
//  pomodoro-task
//

import SwiftUI

/// Root of the Floating Panel. The panel window is borderless and transparent,
/// so this view draws the whole visible surface — material, corner radius, and
/// border.
///
/// Task CRUD, the end-of-session prompt, and History join the timer pane here in
/// later Phase 2 steps.
struct PanelRootView: View {
    let manager: TimerManager
    let store: DataStore

    var body: some View {
        VStack(spacing: 14) {
            TimerPaneView(manager: manager, store: store)

            Divider()

            HStack {
                Text("⌥⇧Space to toggle · esc to close")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)

                Spacer()

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(.secondary)
                .keyboardShortcut("q", modifiers: .command)
            }
        }
        .padding(20)
        .frame(width: 420)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(.separator, lineWidth: 0.5)
        )
    }
}

#Preview {
    PanelRootView(manager: TimerManager(), store: DataStore())
}
