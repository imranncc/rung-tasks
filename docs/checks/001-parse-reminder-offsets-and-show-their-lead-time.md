# Parse reminder offsets and show their lead time

Calendar durations and picker labels share one minute value.

## Expected result

Decode -P1DT12H as 2160 minutes and round-trip zero without a negative sign.

## Counterexample

Treat hours as minutes and the 36-hour offset becomes shorter than 2160 minutes.

## Verification

[Recorded checks](../evidence/001.txt) · [All decisions](README.md)

Retest with a second locale and a clean development store.
