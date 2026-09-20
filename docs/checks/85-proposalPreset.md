# Validate proposed ladders before inserting a preset

A negative offset is later clamped into an unexpected on-time alert.

## Expected result

Reject the negative preset and normalize duplicate rungs on the valid preset.

## Counterexample

Clamping invalid input creates an alarm the user never approved.

## Verification

[Recorded checks](../evidence/085.txt) · [All decisions](README.md)

Recheck with a signed disposable store.
