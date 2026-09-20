# Preserve existing alarms on a malformed reminder edit

A partially valid minute list cannot be applied as a complete replacement.

## Expected result

Keep the original hour warning after a mixed negative and positive edit.

## Counterexample

Filtering only the bad value loses the original alarm.

## Verification

[Recorded checks](../evidence/086.txt) · [All decisions](README.md)

Recheck with a signed disposable store.
