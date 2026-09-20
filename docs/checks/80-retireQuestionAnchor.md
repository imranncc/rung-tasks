# Retire a waiting schedule when its time is supplied

A later request for a date should start its own cadence.

## Expected result

Resolve a missing time and verify both waiting state and origin clear.

## Counterexample

Clear only the flag and an old anchor affects the next request.

## Verification

[Recorded checks](../evidence/080.txt) · [All decisions](README.md)

Recheck with a signed disposable store.
