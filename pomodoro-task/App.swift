//
//  App.swift
//  pomodoro-task
//

import SwiftUI

/// Thin SwiftUI shell. All real setup happens in `AppDelegate` — the Menu Bar
/// Item and Floating Panel are hand-managed AppKit objects, not scenes (ADR
/// 0002).
@main
struct pomodoro_taskApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // The app has no windows of its own. `Settings` is an empty scene that
        // creates nothing until opened, which satisfies `App`'s requirement for
        // a body without putting a window on screen.
        Settings {
            EmptyView()
        }
    }
}
