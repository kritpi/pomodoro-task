# pomodoro-task

A minimalist macOS menu bar Pomodoro timer with lightweight task tracking, built for developers. Single bounded context — timer engine, task tracking, and session history all live in one app.

## Language

**Session**:
One timer interval of a specific `SessionType` (Focus, Short Break, or Long Break) running from Start to either natural completion or Skip/Reset. A Session is *untracked* by default — it does not require an active Task.
_Avoid_: Pomodoro (ambiguous — see below), interval, cycle

**Pomodoro**:
A completed Focus Session specifically — i.e. a Focus Session that counted down to zero naturally (not skipped or reset). This is the unit counted by the daily/lifetime counters and by a Task's estimated/completed counts.
_Avoid_: Focus session (use when talking about the timer mechanics; use "Pomodoro" when talking about the completed, countable unit)

**Menu Bar Item**:
The `NSStatusItem` in the macOS menu bar. Purely a read-only status indicator (current SessionType + countdown) — as of Phase 2 it carries no dropdown or menu of its own. Clicking it toggles the Floating Panel.
_Avoid_: Status item (fine as a synonym, but prefer "Menu Bar Item" for consistency), dropdown (no longer applicable — the dropdown was removed in favor of the Floating Panel)

**Floating Panel**:
The single centered, borderless `NSPanel` (Spotlight/Raycast-style) that houses all interactive UI — timer controls, Task CRUD, the end-of-session prompt, and History. Toggled by a global hotkey or by clicking the Menu Bar Item; not anchored to the Menu Bar Item's position.
_Avoid_: Popover, panel (alone, ambiguous), dropdown

**Task**:
A unit of work the user is tracking, with an estimated Pomodoro count. Optional — a Session can run with no active Task ("untracked"). Only defined starting Phase 2; does not exist in the Phase 1 codebase.
_In code_: the type is named `TaskItem`, not `Task` — a bare `Task` would shadow Swift concurrency's `Task` in every file that touches it. "Task" remains the domain term in prose, UI, and commits.

**Active Task**:
The Task currently selected as the target for the in-progress (or about-to-start) Focus Session. At most one Task is active at a time. A Session with no Active Task is untracked.

**History**:
The chronological, append-only, immutable record of every naturally-completed Focus Session (i.e. every Pomodoro), each entry showing a *snapshot* of its Task's title (or "No task" if untracked) captured at completion time, timestamp, Progress% (if a Task was attributed), and note text. Breaks, skipped Sessions, and reset Sessions are never logged here. A History entry's Task title snapshot is independent of the Task's current state — it survives the Task being renamed, completed, or deleted.
_Avoid_: Session log, activity log (use "History" specifically for this completed-Pomodoro record)

**Progress**:
The user's own subjective assessment (0–100%) of how done a Task is, set via the end-of-session slider. Independent of — and not reconciled with — the Task's completed/estimated Pomodoro count, which is a separate, objective figure.
_Avoid_: Completion (ambiguous with the completed-Pomodoro count; use "Progress" only for the slider value)

## Decisions

- A Focus Session does **not** require an Active Task. Untracked sessions still count toward daily/lifetime Pomodoro totals but aren't attributed to any Task.
- The end-of-session progress/note prompt only appears when the completed Focus Session had an Active Task.
- If the Active Task changes mid-Session (before natural completion), the Task active *at the moment the Session completes* gets the Pomodoro credit — not the Task active at start, and not a split. Pomodoro counts stay integers; any context-switching detail belongs in the end-of-session note, not in the count.
- A Task's Progress% and completed/estimated Pomodoro count are shown independently and never unified into one progress bar or reconciled with each other.
- Progress belongs to the **Task**, not to a single Pomodoro. It carries across Sessions: the end-of-session slider opens at the Task's current Progress so a later Pomodoro nudges it forward instead of re-entering it from zero. Each History entry still records the value as it stood at that Pomodoro, so History reads as movement (`50% → 70%`).
- The end-of-session note is per-Session, so the editor always starts empty — but the Task's previous note is shown above it read-only, as context for writing the new one. A blank submission leaves the previous note in place rather than erasing it.
- Task completion (the strikeout) is a manual, explicit user action (e.g. checkbox) only. It is never auto-triggered by Progress reaching 100% or completed Pomodoros reaching the estimate.
- Deleting the Active Task while a Session is running does not block or reset the Session — it just clears the Active Task, and the running Session becomes untracked (same as if no Task had ever been selected).
- Completed Tasks are hidden from the active-task picker by default. Explicitly selecting a completed Task as the Active Task automatically reopens it (clears the completed flag) — there is no separate "reopen" action.
- The Floating Panel dismisses on Escape and on click-outside, appears centered on whichever screen currently has the mouse cursor, and steals focus/becomes key window on open (so keyboard input works immediately).
- When a Focus Session with an Active Task completes naturally, the Floating Panel auto-opens directly to the end-of-session prompt (Phase 2). This is expected to be softened once Phase 3 native notifications exist (e.g. notify instead of force-opening).
- A Task's completed Pomodoro count can exceed its estimate (shown as an overrun, e.g. "6/4"), and is never capped. The estimate is never silently auto-adjusted to match actuals — it stays the user's original guess.
- The end-of-session note is plain-text input (raw markdown syntax, no live/WYSIWYG conversion while typing) in Phase 2, rendered read-only as formatted markdown wherever it's displayed (e.g. History). Inline WYSIWYG editing is deferred to a later phase (see ADR 0004).
- A completed **Break** Session does not open the Floating Panel or prompt at all — it silently advances to the next Focus Session and the Menu Bar Item flips to 🍅. There is no Progress or note to capture for a Break, so stealing focus would interrupt for nothing. Surfacing Break completion is left to Phase 3 notifications. (The auto-open rule above applies to Focus Sessions only.)
- A completed Pomodoro's History entry is written the **moment the Session completes**, before the prompt is answered; the prompt then fills in Progress and the note on that same entry. A finished Pomodoro is earned, and dismissing the prompt must never cost it. This does not license editing History after the fact — whether a *past* entry's note can be edited is still an open question.
- Switching the Active Task while the prompt is open does not redirect the credit. The prompt is bound to the entry captured at completion.
- Global hotkeys are hardcoded and permission-free: `⌥⇧P` start/pause, `⌥⇧S` skip, `⌥⇧R` reset, `⌥⇧Space` toggle the Floating Panel. No user-remapping UI in Phase 2 (see ADR 0005).
- An in-progress Session does **not** survive app relaunch — `targetEndTime` and the Active Task are in-memory only, so a relaunch mid-Session starts fresh at 25:00 and untracked. Accepted deliberately: for a long-running menu bar utility a relaunch mid-Session is rare, and crash-safe Session persistence isn't worth the complexity yet. Do not "fix" this unprompted.
