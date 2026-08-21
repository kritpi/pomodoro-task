> **Superseded by [ADR 0007](0007-task-centric-model.md).** Entries are no longer displayed, so the snapshot has no display job left, and linking now goes through a stable `taskID` that survives a rename. The snapshot is kept in a reduced role: keeping a row orphaned by a deleted Task identifiable. The reasoning below is retained as the record of why it was chosen.

# History stores a Task title snapshot, not a live reference

A History entry (one per completed Pomodoro) could reference its Task either as a live foreign key (SwiftData relationship) or as a copied title string captured at write time. We chose the snapshot: History entries store the Task's title as it was when the Pomodoro completed, independent of the Task's later lifecycle.

This matters because deleting a Task must not destroy or degrade the History entries already attributed to it — History is meant to be an append-only work journal, and a live reference would either cascade-delete History (destroying the journal) or force every History read to null-check a possibly-deleted relationship and fall back to a generic "No task" label, losing which task it actually was. A snapshot means a deleted Task still reads as "Fix login bug" in History rather than becoming indistinguishable from a genuinely untracked session.

Consequence: renaming a Task does not retroactively update its old History entries' displayed title — this is intentional (each entry reflects the task name at the time, not the task's current name).
