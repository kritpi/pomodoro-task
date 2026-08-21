# Drop MenuBarExtra for a manually-managed NSStatusItem + NSPanel

Phase 1 built the menu bar integration with SwiftUI's `MenuBarExtra(.window)`, which couples the status item's click behavior to its own anchored dropdown. Phase 2 redefines the UI shape: the menu bar item becomes a purely read-only status indicator (current `SessionType` + countdown, no interactive dropdown), and all interactive UI (timer controls, Task CRUD, end-of-session prompt, History) moves into a single unified floating panel styled like Spotlight/Raycast — centered on screen, not anchored to the status item, toggled by both a global hotkey and a click on the status item.

`MenuBarExtra` has no supported way to make a status item click open a *different*, unrelated window instead of its own dropdown. We're dropping it in favor of a manually-managed `NSStatusItem` (with an `NSHostingView` for the read-only SwiftUI label) plus a separately-managed `NSPanel` (borderless, floating, centered) for the unified panel, with our own click handler and show/hide/focus lifecycle.

This is a significant rework of [App.swift](../../pomodoro-task/App.swift) and effectively obsoletes Phase 1's `MenuBarView.swift` as a dropdown — chosen deliberately for full control over click behavior, window lifecycle, and focus management (needed for "keyboard-first" Spotlight-style interaction), which `MenuBarExtra` cannot provide.
