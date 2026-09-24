# Verify that undo clears the timestamp on the return trip

The reverse edit needs its own readback. A former completion timestamp must not leak into the open state.

## Expected result

Complete on the phone and reopen on the Mac. Read both fields on the phone. The main trace should print `verified`. Run the unit suite for the control traces.

## Counterexample

Leave the old timestamp attached and the open observation must fail.

## Verification

[Recorded checks](../evidence/134.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
