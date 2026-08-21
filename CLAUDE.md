# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

A minimalist native macOS Menu Bar Pomodoro & task-tracking app for developers: a read-only status item showing tomato state + live countdown, plus a centered Spotlight/Raycast-style **Floating Panel** housing all interactive UI (timer controls, task tracking, progress notes, session history). The app is a background agent (no Dock icon, no main window) — `LSUIElement = true` is set via `INFOPLIST_KEY_LSUIElement` in the build settings.

Read [`CONTEXT.md`](CONTEXT.md) before writing code: it defines the ubiquitous language (Session, Pomodoro, Menu Bar Item, Floating Panel, Task, Active Task, History, Progress) and the domain decisions. Use that vocabulary in code, comments, and commits — a completed Focus Session is a **Pomodoro**; the floating window is the **Floating Panel**, never "popover" or "dropdown".

Architecture decisions live in [`docs/adr/`](docs/adr/) and supersede any older description elsewhere:

| ADR | Decision |
|---|---|
| [0001](docs/adr/0001-derive-pomodoro-counts-from-history.md) | Derive daily/lifetime counts from History; no standalone counters |
| [0002](docs/adr/0002-appkit-status-item-and-floating-panel.md) | Hand-rolled `NSStatusItem` + `NSPanel`; **no `MenuBarExtra`** |
| [0003](docs/adr/0003-history-snapshots-task-title.md) | *Superseded by 0007.* History stored a Task title snapshot, not a relationship |
| [0004](docs/adr/0004-defer-wysiwyg-note-editor.md) | Plain-text note input + read-only markdown render; WYSIWYG deferred |
| [0005](docs/adr/0005-carbon-hotkeys-over-accessibility-monitors.md) | Global hotkeys via Carbon `RegisterEventHotKey`; no Accessibility permission |
| [0006](docs/adr/0006-store-per-task-pomodoro-counts.md) | Per-task Pomodoro counts are stored on the Task; daily/lifetime stay derived |
| [0007](docs/adr/0007-task-centric-model.md) | Task is the record with one living note; the log is counting substrate. **Supersedes 0003** |

## Build & Run

This is an Xcode project (`pomodoro-task.xcodeproj`), scheme `pomodoro-task`, target `pomodoro-task`. There is no SPM package manifest and **no test target** — use `xcodebuild` or Xcode itself.

```bash
xcodebuild -project pomodoro-task.xcodeproj -scheme pomodoro-task -configuration Debug build
```

Run a single test (once a test target exists — one has to be created first):

```bash
xcodebuild test -project pomodoro-task.xcodeproj -scheme pomodoro-task -destination 'platform=macOS' -only-testing:pomodoro-taskTests/SomeTestClass/testSomeMethod
```

Open in Xcode for interactive development/debugging:

```bash
open pomodoro-task.xcodeproj
```

- Deployment target: macOS 26.5 (`MACOSX_DEPLOYMENT_TARGET`)
- Swift version: 5.0 (write Swift 5.9+ idioms per the project brief)
- Bundle ID: `amp2q.pomodoro-task`
- **App Sandbox is on** (`ENABLE_APP_SANDBOX = YES`). This rules out anything needing Accessibility trust — notably `NSEvent.addGlobalMonitorForEvents` for hotkeys, which registers fine and then never fires. See ADR 0005.
- The target uses a `PBXFileSystemSynchronizedRootGroup`: new `.swift` files dropped into `pomodoro-task/` join the target automatically, with no `.pbxproj` editing.

## Architecture

MVVM with clean separation of three layers:

- **UI layer** — SwiftUI views only: the read-only Menu Bar Item label and the Floating Panel's panes (timer, task list, end-of-session prompt, History). Views are dumb renderers of view-model state, with no timer or persistence logic. The window lifecycle around them (`NSStatusItem`, `NSPanel`, focus, dismissal) is AppKit, owned by `AppDelegate` and its controllers.
- **Service/Timer layer** — `TimerManager` owns the Pomodoro state machine and countdown: 25-min focus / 5-min short break / 15-min long break after every 4th cycle. It drives Menu Bar Item state (🍅 focus, ☕️ short break, 🎉 long break) and exposes Start/Pause/Skip/Reset independent of any view. It reports completed Pomodoros through a callback and never imports SwiftData.
- **Data layer** — SwiftData models (`TaskItem`, `HistoryEntry`) behind `DataStore`. `TaskItem` is the record — it owns its Progress and one living note; `HistoryEntry` is an unlisted per-Pomodoro log that exists to count and to date work (ADR 0007). Keep persistence out of the timer and view layers.

## Feature Roadmap (for scoping work)

1. **Phase 1 (MVP)** — *complete.* Menu bar status item with live countdown; core timer logic (25/5/15 with the 4-cycle long-break rule); Start/Pause/Skip/Reset controls; lifetime/daily completed-Pomodoro counter.
2. **Phase 2** — *feature-complete, pending full on-device verification.* Global hotkeys; the AppKit status item + Floating Panel rewrite (ADR 0002); SwiftData layer; task CRUD with estimated Pomodoro counts; end-of-session prompt (0–100% progress slider + plain-text markdown note); switching Active Task mid-Session; completed-task strikeout and History log.
3. **Phase 3** — custom tomato vector/Lottie animations per timer state; native macOS notifications and audio chimes.

When implementing a feature, place it in the phase-appropriate layer above rather than mixing timer/persistence/UI concerns in one type.
