# Progress Log

## Milestone 1: Core Timer Engine & Menu Bar UI — complete, architecture since superseded

**Status:** Built and committed. Builds cleanly (`xcodebuild` — `BUILD SUCCEEDED`, no warnings from project code). The timer engine carries forward into Phase 2; **the menu bar integration does not** — see the ADR 0002 note below.

### What was built

- [`pomodoro-task/TimerManager.swift`](../pomodoro-task/TimerManager.swift) — `@Observable` Pomodoro state machine. **Carried forward.**
  - `SessionType` enum: `.focus` (25m, 🍅), `.shortBreak` (5m, ☕️), `.longBreak` (15m, 🎉).
  - Timestamp-based countdown: stores `targetEndTime: Date?` on `start()` and recomputes `remainingSeconds` from it every second (via a `Timer.publish` tick used only as a UI refresh signal), instead of naively decrementing a counter. Keeps the countdown accurate across app/system sleep or timer throttling.
  - Controls: `start()`, `pause()`, `skip()`, `reset()`.
  - Cycle logic: after 4 completed focus sessions, the next break is `.longBreak` instead of `.shortBreak`; cycle count resets after a long break.
  - Daily/lifetime counters via `UserDefaults`. **Being removed in Phase 2** — [ADR 0001](adr/0001-derive-pomodoro-counts-from-history.md) derives these from History instead.
- [`pomodoro-task/MenuBarView.swift`](../pomodoro-task/MenuBarView.swift) — the `.window`-style dropdown. **Superseded**: [ADR 0002](adr/0002-appkit-status-item-and-floating-panel.md) removes the dropdown entirely; this view is repurposed as the Floating Panel's timer pane.
- [`pomodoro-task/App.swift`](../pomodoro-task/App.swift) — `MenuBarExtra(.window)` entry point. **Superseded**: ADR 0002 replaces it with a hand-rolled `NSStatusItem` + `NSPanel` under an `AppDelegate`.
- Removed the default template's `pomodoro_taskApp.swift` and `ContentView.swift`.
- `project.pbxproj`: `INFOPLIST_KEY_LSUIElement = YES` in both Debug and Release so the app runs as a background agent with no Dock icon. Verified `true` in the built `.app`'s `Info.plist`.

### Design decisions confirmed during planning

- Menu bar status item shows emoji + live `mm:ss`, not emoji-only.
- Skip advances the state machine but does **not** count toward completed-Pomodoro totals.
- Old `WindowGroup`/`ContentView` boilerplate was removed rather than left in place.

### Why the Phase 1 verification checklist was retired

Milestone 1's on-device checklist was never completed, and ADR 0002 rewrites the entry point, the status item, and the click behavior — so most of its items no longer describe anything that exists. It has been replaced wholesale by the Phase 2 verification list below, which exercises the AppKit implementation instead.

One carried-over note: running from Xcode logged `Unable to re-register with Process Instance Registry ... com.apple.linkd.autoShortcut`. Working theory remains that this is benign system-log noise from the Shortcuts suggestion service, common for `LSUIElement` apps with no Dock icon to register against. Re-check whether it still appears under the AppKit entry point; only investigate if it correlates with an actual crash or a `Fatal error:` / Swift stack trace nearby.

---

## Milestone 2: Phase 2 — Floating Panel, tasks, history — in progress

Design was locked before implementation in a grilling + domain-modeling session that produced [`CONTEXT.md`](../CONTEXT.md) and [`docs/adr/0001`–`0005`](adr/). Those artifacts are authoritative; this log records what has actually been built.

### Sequence

| Step | Scope | Status |
|---|---|---|
| 0 | Reconcile `CLAUDE.md` / `PROGRESS.md` with ADR 0002; capture the hotkey spec and the relaunch limitation | done |
| 1 | Global hotkeys (`HotKeyManager.swift`) | done |
| 2 | ADR 0002 rewrite: `NSStatusItem` + `NSPanel`, focus & dismissal lifecycle | done |
| 3 | SwiftData layer (`TaskItem`, `HistoryEntry`); drop the `UserDefaults` counters per ADR 0001 | done |
| 4 | Task CRUD + Active Task selection | done |
| 5 | End-of-session prompt (progress slider + plain-text note) | done |
| 6 | History view with read-only markdown rendering | done |

### Decisions made during Phase 2 implementation

- **Global hotkeys use Carbon `RegisterEventHotKey`, not Accessibility event monitors.** The original spec called for `NSEvent.addGlobalMonitorForEvents` plus an `AXIsProcessTrustedWithOptions` permission prompt. That cannot work here: the target sets `ENABLE_APP_SANDBOX = YES`, and a sandboxed process cannot become Accessibility-trusted, so the monitor would register successfully and then silently never fire. `RegisterEventHotKey` works inside the sandbox and needs no permission at all, which removes the permission-prompt UI from the phase. See [ADR 0005](adr/0005-carbon-hotkeys-over-accessibility-monitors.md).
- **Hotkeys:** `⌥⇧P` start/pause · `⌥⇧S` skip · `⌥⇧R` reset · `⌥⇧Space` toggle the Floating Panel. Hardcoded; no remapping UI this phase.
- **A completed Break does nothing** — no panel, no prompt; the Menu Bar Item just flips to 🍅. There is no Progress or note to capture for a Break, so stealing focus would interrupt for nothing. Surfacing Break completion is left to Phase 3 notifications.
- **The Active Task lives on a `SessionCoordinator`, not on `TimerManager`.** The Active Task is a `TaskItem` — a SwiftData model — and CLAUDE.md keeps persistence out of the timer layer. `TimerManager` stays a pure state machine that reports a Pomodoro finished; the coordinator decides what it was for and writes it down.
- **A Task's own completed-Pomodoro count is stored on the Task, not derived from History.** ADR 0003 gives History only a title *snapshot*, so counting entries by title would zero a Task's count on rename and pool the counts of two same-titled Tasks. Daily/lifetime totals stay derived because they never filter by task identity. See [ADR 0006](adr/0006-store-per-task-pomodoro-counts.md).
- **The SwiftData model is named `TaskItem`, not `Task`** — a bare `Task` shadows Swift concurrency's `Task` in every file that touches it. "Task" stays the domain term in prose and UI.
- **History notes render with `inlineOnlyPreservingWhitespace`, not `.full`.** That keeps the note's line breaks and styles bold/italic/code/links, at the cost of leaving block markers like `##` and `- ` literal. `.full` interprets those but flattens a multi-line note into one paragraph when handed to `Text`, which reads worse for the blockers-and-next-steps notes this field is for. Revisit if notes turn out to lean on headings and lists.
- **A completed Pomodoro is banked immediately, not on prompt submission.** The History entry is written the moment the Session completes and the prompt fills in Progress and the note afterwards, so dismissing the prompt costs the note but never the Pomodoro.
- **`fastForwardToEnd()` is a `#if DEBUG` affordance** for reaching end-of-session behavior without waiting 25 minutes. Unlike `skip()` it takes the same path a natural completion does, so it *does* count and *does* raise the prompt — that is the point of it. It is debug-only because in a release build it would be a one-click way to inflate your own Pomodoro counts.
- **An in-progress Session does not survive relaunch** — accepted limitation, deliberately not fixed. See `CONTEXT.md`.

### Rework: the Task becomes the record (ADR 0007)

Using the app showed the Phase 2 model inverted. Notes were per-Session, so every Pomodoro created a new one instead of editing the existing one; the History pane logged every change when the question was "where does each task stand"; and a Task showed no note and couldn't be opened. Resolved by interview and reworked: the Task owns one living note, the per-Pomodoro log becomes unlisted counting substrate linked by a stable `taskID`, History becomes the **Done** pane, and clicking a Task opens a detail view that doubles as the end-of-session screen. Markdown now renders properly — headings, lists, inline styling — via a line-based renderer, since `AttributedString` alone either ignores block syntax or flattens line breaks.

This supersedes ADR 0003. Migration folds old per-entry notes into each Task's living note rather than keeping only the newest; `HistoryEntry.note` is retained unwritten until that is confirmed against real data, then removed in a follow-up.

**A bug the retention caught:** the first migration deduped merged notes with `contains`, so a note of `"no"` was silently dropped as a substring of `"no2"`. Nothing was lost only because the source column still existed. Compare whole segments, not substrings.

### Bug: Progress did not carry across Pomodoros (fixed)

Reported after using the app: logging 50% on a task, then running a second Pomodoro, showed an empty prompt again. Reading the live store confirmed **no data loss** — both entries held their progress and notes, and the task's count matched its History rows. Two real defects behind the report:

- Progress was stored only per History entry, so the prompt reopened at 0% every time. Progress is Task state that History samples (see the amendment to [ADR 0006](adr/0006-store-per-task-pomodoro-counts.md)); it now lives on `TaskItem` and the slider opens where the Task actually is. The previous note is shown read-only above an empty editor, since a note is per-Session.
- Repeat Pomodoros on one task read as duplicate tasks. History is one row per Pomodoro by definition — correct — but every row was headlined by the task title in its own card. Rows are now marked 🍅, grouped under day headings, show Progress as movement (`50% → 70%`), and dim a title repeated from the row above.

Stores written before Progress lived on the Task are bridged once at startup, matching on the title snapshot. Idempotent, and a Task renamed since its entries were written is left untouched rather than mismatched.

### Bug: Auto Layout recursion crash (fixed, `ac521b0`)

The first cut of step 2 segfaulted ~15s after launch with `EXC_BAD_ACCESS`, "Thread stack size exceeded due to excessive recursion", with no user interaction. Two independent instances of one defect: an `NSHostingView` pinned inside the `NSStatusBarButton`, and the panel's `NSHostingController` built at launch outside any window. Both left SwiftUI's geometry updates and the Auto Layout engine retriggering each other with nothing to settle against. See the implementation note appended to [ADR 0002](adr/0002-appkit-status-item-and-floating-panel.md).

**Verification lesson:** the crash needed ~15 seconds to build up. A short "is the process alive?" check right after launch passes and proves nothing. Give this app a sustained run (60s+) before calling a menu bar change verified.

### Verification (to run once steps 1–6 land)

- [x] Menu bar shows `🍅 25:00`; no Dock icon; app stays running. *(confirmed on-device 2026-08-21, after fixing the Auto Layout recursion crash — see below)*
- [x] With another app focused: `⌥⇧P` starts and pauses, `⌥⇧S` skips to Short Break without incrementing counts, `⌥⇧R` resets to 25:00. *(confirmed on-device 2026-08-21)*
- [x] `⌥⇧Space` and clicking the Menu Bar Item both toggle the Floating Panel; it opens centered on the cursor's screen, takes keyboard input immediately, and dismisses on Escape and on click-outside. *(confirmed on-device 2026-08-21)*
- [ ] Create a Task with an estimate, make it Active, let a Focus Session complete → the panel auto-opens to the end-of-session prompt; submitting progress + a markdown note writes a History entry. *(use the debug ⏭ fast-forward button rather than waiting 25 minutes)*
- [ ] History shows the entry with its note rendered as formatted markdown; daily/lifetime counts incremented.
- [ ] Switching between the Tasks and History panes does not resize the panel.
- [ ] Rename then delete that Task → the History entry keeps the original title (ADR 0003) and the counts do not change.
- [ ] Let a Break complete → nothing opens; Menu Bar Item flips to 🍅.
- [ ] After 4 completed Pomodoros, the break is a Long Break (🎉).
- [ ] Countdown stays accurate after the Mac sleeps/wakes mid-Session.
