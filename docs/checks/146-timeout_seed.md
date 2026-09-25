# Replay the grace period before installing default lists

A failed or unfinished import cannot resolve the initial wait. The app eventually needs a local fallback.

## Expected result

At seven seconds wait through a failed receive. At eight permit the fallback. The main trace should print `fallback`. Run the unit suite for the control traces.

## Counterexample

An export or a running callback must not release the bootstrap early.

## Verification

[Recorded checks](../evidence/146.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
