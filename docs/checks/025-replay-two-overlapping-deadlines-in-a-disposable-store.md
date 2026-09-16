# Replay two overlapping deadlines in a disposable store

A reviewer needs to see a slot refill after completion without enabling notifications.

## Expected result

At 10:00 UTC import twice, limit to two slots, complete Open dome and require both Align lens requests.

## Counterexample

Skip the second import guard and the replay exceeds two stored tasks.

## Verification

[Recorded checks](../evidence/025.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
