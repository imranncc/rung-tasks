# Verify both completion markers at the receiving store

An acknowledged version alone cannot reveal whether the receiver lost the timestamp. Compare an independent fictional observation.

## Expected result

Read back both the Boolean and the original completion instant on Mac. The main trace should print `verified`. Run the unit suite for the control traces.

## Counterexample

A receiver with the right revision but no timestamp must fail.

## Verification

[Recorded checks](../evidence/133.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
