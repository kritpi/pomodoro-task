# The Task is the record; the Pomodoro log is counting substrate

**Supersedes [ADR 0003](0003-history-snapshots-task-title.md).**

Phase 2 made History the primary record: one entry per completed Pomodoro, each carrying its own frozen note, with Tasks a thin picker beside it. Using the app showed that model inverted. Every Pomodoro produced a *new* note instead of letting the existing one be edited, so a task's running state — blockers, next steps — was scattered across snapshots none of which was current. The History pane logged every change when the question being asked of it was "where does each task stand". And a Task showed no note and couldn't be opened, leaving the one piece of writing that mattered unreachable from the thing it described.

So the Task becomes the aggregate root. It owns its estimate, its Pomodoro count, its Progress, and **one living note** edited over time. Log entries are never displayed as a list; they exist to count (every entry is one Pomodoro, so the row count is the lifetime total — ADR 0001 is unchanged and reinforced) and to date a Task's work for a summary line. What was the History pane is now a **Done** pane: finished Tasks, ordered by when they were finished.

Entries link to their Task by a stable `taskID` rather than by the title snapshot. This is the specific reversal of ADR 0003. That ADR chose a snapshot so deleting a Task couldn't cascade-delete or degrade the journal, and its reasoning held while entries were *displayed* — a deleted Task still read as "Fix login bug" rather than collapsing to "No task". Now that entries are never shown, the snapshot has no display job left, while the Task detail view needs to find its own entries and must keep doing so across a rename, which a title match cannot survive. The snapshot is kept, demoted: its only remaining purpose is to leave a row orphaned by a deleted Task identifiable rather than anonymous.

The single note is a deliberate loss of granularity. There is no longer a record of what was written on Tuesday specifically. That is the point — the field's content is the *current* state of the work, and four stale snapshots of it were worth less than one accurate line.

Consequences:

- **Deleting a Task destroys its note**, which ADR 0003 was written to prevent. Mitigated by making completion the normal end state — a finished Task stays in Done rather than being deleted — and by confirming a delete that would discard earned Pomodoros. Deleting never changes the totals: the log rows survive and keep counting, because clearing a roster is not disowning work already done.
- **Untracked Pomodoros appear nowhere.** They count toward the daily and lifetime totals and have no row, since the roster lists Tasks and they have no Task.
- **The stored type keeps the name `HistoryEntry`** although "History" has left the ubiquitous language. Renaming a `@Model` is a schema migration whose risk is not worth the tidiness; treat the name as legacy.
- Migration folds each Task's old per-entry notes into its living note rather than keeping only the most recent, so nothing already written is silently discarded. `HistoryEntry.note` is retained unwritten until that migration is confirmed against real data — a column cannot be dropped by the same change that depends on having read it.
