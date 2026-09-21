# Retire delivered reminders when their rung or date vanishes

The earliest remaining alarm cannot establish that a later offset is still enabled.

## Expected result

Remove a 30-minute rung while keeping the hour warning. Then remove the date.

## Counterexample

Comparing only the earliest fire leaves both obsolete notices.

## Verification

[Recorded checks](../evidence/097.txt) · [All decisions](README.md)

Recheck with a signed disposable store.
