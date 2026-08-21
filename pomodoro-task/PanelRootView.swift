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
    let coordinator: SessionCoordinator

    @State private var pane: Pane = .tasks

    private enum Pane: CaseIterable {
        case tasks
        case history

        var title: String {
            switch self {
            case .tasks: "Tasks"
            case .history: "History"
            }
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            // A completed Pomodoro takes over the whole panel — the prompt is
            // the only thing worth doing in the moment it appears.
            if let prompt = coordinator.pendingPrompt {
                SessionPromptView(
                    prompt: prompt,
                    onSubmit: { progress, note in
                        coordinator.submitPrompt(progressPercent: progress, note: note)
                    },
                    onDismiss: { coordinator.dismissPrompt() }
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

                Group {
                    switch pane {
                    case .tasks:
                        TaskListView(store: store, coordinator: coordinator)
                    case .history:
                        HistoryView(store: store)
                    }
                }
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
