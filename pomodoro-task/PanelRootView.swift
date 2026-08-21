//
//  PanelRootView.swift
//  pomodoro-task
//

import SwiftUI

/// Root of the Floating Panel. The panel window is borderless and transparent,
/// so this view draws the whole visible surface — material, corner radius, and
/// border.
struct PanelRootView: View {
    let manager: TimerManager
    let store: DataStore
    let coordinator: SessionCoordinator

    @State private var pane: Pane = .active

    private enum Pane: CaseIterable {
        case active
        case done

        var title: String {
            switch self {
            case .active: "Active"
            case .done: "Done"
            }
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            // An open Task takes over the whole panel. This is both the
            // end-of-session prompt and the way to read or edit a Task any
            // time — they're the same screen (ADR 0007).
            if let task = coordinator.openTask {
                TaskDetailView(
                    task: task,
                    summary: store.sessionSummary(for: task),
                    onSave: { progress, note in
                        coordinator.save(task, progressPercent: progress, note: note)
                        coordinator.closeDetail()
                    },
                    onClose: { coordinator.closeDetail() },
                    isSessionEnd: manager.currentSession != .focus
                )
            } else {
                TimerPaneView(manager: manager, store: store, coordinator: coordinator)

                Divider()

                Picker("", selection: $pane) {
                    ForEach(Pane.allCases, id: \.self) { pane in
                        Text(pane.title).tag(pane)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                TaskRosterView(
                    store: store,
                    coordinator: coordinator,
                    showsCompleted: pane == .done
                )
                // One fixed box for both panes, so switching between them can
                // never change the panel's height.
                .frame(height: 208)
            }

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
    let manager = TimerManager()
    let store = DataStore(inMemory: true)
    return PanelRootView(
        manager: manager,
        store: store,
        coordinator: SessionCoordinator(timerManager: manager, store: store)
    )
}
