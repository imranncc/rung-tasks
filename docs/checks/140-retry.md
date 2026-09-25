# Distinguish a timed-out retry from a completed export

The sender waits up to thirty seconds. A timeout leaves the operation uncertain and must not clear pending work.

## Expected result

Capture a prior success, start a wait, receive an unrelated import and reach the deadline. The main trace should print `timeout`. Run the unit suite for the control traces.

## Counterexample

Counting any callback as an export reports success when the send lane did not move.

## Verification

[Recorded checks](../evidence/140.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
