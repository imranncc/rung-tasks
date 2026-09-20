# Require the complete task title for a proposed deletion

A unique prefix today can refer to a different task after a sync.

## Expected result

Deny a short prefix and permit the full case-insensitive title.

## Counterexample

Reusing the edit prefix resolver alone deletes the row.

## Verification

[Recorded checks](../evidence/087.txt) · [All decisions](README.md)

Recheck with a signed disposable store.
