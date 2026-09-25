# Release a cancelled wait without dropping pending writes

Cancelling a user wait does not cancel mirroring. A late callback still belongs to its original send lane.

## Expected result

Cancel the phone wait while a write remains pending. Compare a restart with a late callback. The main trace should print `1`. Run the unit suite for the control traces.

## Counterexample

An old wait that survives cancellation prevents another attempt.

## Verification

[Recorded checks](../evidence/141.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
