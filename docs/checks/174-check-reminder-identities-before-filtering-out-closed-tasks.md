# Check reminder identities before filtering out closed tasks

A predicate for open rows can hide the second owner of an action. Resolve identity across the store before computing the alert window.

## Expected result

Read an isolated store with a dated row and an undated twin. Repeat with the twin completed and restore the valid reminder by changing its identifier.

## Counterexample

The old fetch returns only the dated owner and schedules an unsafe action.

## Verification

[Recorded checks](../evidence/174.txt) · [All decisions](README.md)

Measure the all-row fetch on large stores. Delivery remains a system check.
