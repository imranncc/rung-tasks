# ADR 004 · Preserve disputed completions

Proposed for unattended local repair.

A device can hold an open row and a completed row with one identifier. Choosing the richer row rewards extra offsets and longer notes. Neither proves whether someone reopened the task. Picking the latest timestamp would require trustworthy edit ordering across devices. Asking on every launch would also block repairs of ordinary seed duplicates.

Reserve all repeated identifiers first. Only collapse groups whose rows are open and have no completion timestamp. Keep every member of a disputed group out of appearance matching, including an open row that resembles a third independent task. The widget declines ambiguous actions. This leaves visible duplicates until someone resolves them.

For remaining open rows compare normalized title, exact optional deadline and optional board name as separate fields. A title may contain a separator. Two deadlines may occupy the same second. Preserving both is preferable to deleting an unrelated row. Small clock differences can now leave duplicates.

This is a local heuristic. Two independent open rows with the same three values can still collapse. An all-open repeated ID still takes priority over a changed title. The survivor keeps its own notes and offsets and collects tags. There is no general edit merge or persistent conflict queue. Revisit with stable occurrence identifiers and a reviewed migration before relying on this for concurrent edits.

Run `protectCompletionConflict` and `preserveSeparateDeadlines`. Then run the existing duplicate and mass-deletion cases. A repair that simply disables deletion fails the ordinary duplicate cases.
