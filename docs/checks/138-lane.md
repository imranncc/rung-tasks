# Reconstruct send and receive health independently

Transfer callbacks describe directions. An import success never clears an export failure. Ignore events that finish before the most recent terminal callback.

## Expected result

Interleave receive success with failed and out-of-order send events. The main trace should print `quota`. Run the unit suite for the control traces.

## Counterexample

Using one last-event variable clears a quota error after an unrelated import.

## Verification

[Recorded checks](../evidence/138.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
