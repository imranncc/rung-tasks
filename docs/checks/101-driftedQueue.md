# Treat unfamiliar queue flags as an unavailable estimate

The internal mirror table may change representation. Unknown states cannot establish an empty queue.

## Expected result

Probe a synthetic table containing NULL and 2. Require an unavailable estimate.

## Counterexample

Counting only ones yields a misleading zero.

## Verification

[Recorded checks](../evidence/101.txt) · [All decisions](README.md)

The internal table is an optional diagnostic. Confirm no device decisions depend on its presence.
