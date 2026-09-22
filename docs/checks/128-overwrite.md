# Block a newer counter from overwriting unseen server work

A bulk rewrite can create a newer counter on the stale device. Gate the simulated export on the observed baseline.

## Expected result

Export a newer offline edit before the receiver sees the original. Compare a clean round trip. The main trace should print `conflict`. Run the unit suite for the control traces.

## Counterexample

Accepting revision 9 simply because it exceeds 1 defeats conflict detection.

## Verification

[Recorded checks](../evidence/128.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
