# Ignore expiry callbacks from an older completion

A delayed timer should carry the ticket it was scheduled for. An undo followed by a new completion invalidates the old ticket.

## Expected result

Send the old timer after checking the same row again. Preserve the latest interval. The main trace should print `lens`. Run the unit suite for the control traces.

## Counterexample

A timer keyed by task alone removes a newer completion.

## Verification

[Recorded checks](../evidence/152.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
