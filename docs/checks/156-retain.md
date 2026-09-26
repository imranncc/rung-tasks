# Preserve a received completion through an ordinary edit

Only explicit undo should reopen completed work. Carry the last known local marker into the next revision.

## Expected result

Edit on the receiving Mac and read back the original timestamp on the phone. The main trace should print `verified`. Run the unit suite for the control traces.

## Counterexample

A bare revision increment silently turns the edit into an undo.

## Verification

[Recorded checks](../evidence/156.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
