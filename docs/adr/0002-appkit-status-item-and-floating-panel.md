# Drop MenuBarExtra for a manually-managed NSStatusItem + NSPanel

Phase 1 built the menu bar integration with SwiftUI's `MenuBarExtra(.window)`, which couples the status item's click behavior to its own anchored dropdown. Phase 2 redefines the UI shape: the menu bar item becomes a purely read-only status indicator (current `SessionType` + countdown, no interactive dropdown), and all interactive UI (timer controls, Task CRUD, end-of-session prompt, History) moves into a single unified floating panel styled like Spotlight/Raycast — centered on screen, not anchored to the status item, toggled by both a global hotkey and a click on the status item.

`MenuBarExtra` has no supported way to make a status item click open a *different*, unrelated window instead of its own dropdown. We're dropping it in favor of a manually-managed `NSStatusItem` plus a separately-managed `NSPanel` (borderless, floating, centered) for the unified panel, with our own click handler and show/hide/focus lifecycle.

This is a significant rework of [App.swift](../../pomodoro-task/App.swift) and effectively obsoletes Phase 1's `MenuBarView.swift` as a dropdown — chosen deliberately for full control over click behavior, window lifecycle, and focus management (needed for "keyboard-first" Spotlight-style interaction), which `MenuBarExtra` cannot provide.

## Implementation note: keep SwiftUI out of the status item, and build the panel lazily

This ADR originally specified an `NSHostingView` for the status item's read-only label. That crashes. An `NSHostingView` pinned inside an `NSStatusBarButton` deadlocks Auto Layout: the button's width comes from `statusItem.length` while the pinned constraints try to derive it from the hosting view, so SwiftUI's frame updates and the constraint engine retrigger each other until the stack overflows (`EXC_BAD_ACCESS`, "excessive recursion", a few seconds after launch, with no user interaction needed). The Menu Bar Item now sets the button's plain `title` and observes `TimerManager` via `withObservationTracking`. A read-only line of text gains nothing from SwiftUI, and `NSStatusBarButton` sizes a title natively.

The same loop fires for any `NSHostingController` that exists outside a window — it still runs layout passes, and SwiftUI's geometry updates have no window to settle against. The Floating Panel's hosting controller is therefore created on first `show()`, not at launch, and the panel is sized on demand from `fittingSize` rather than through `NSHostingController.sizingOptions`, which measures continuously and feeds the same loop.

SwiftUI inside the panel is unaffected — the panel's content is ordinary SwiftUI hosted in a real window.
