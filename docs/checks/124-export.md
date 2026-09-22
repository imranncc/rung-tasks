# Bind export evidence to the outstanding task revision

An unrelated export can occur while the expected task remains queued. Require the exact write before acknowledging it.

## Expected result

Acknowledge Lens once, then repeat with another task and another revision. The main trace should print `exported`. Run the unit suite for the control traces.

## Counterexample

Clearing the entire queue on any export incorrectly acknowledges Dome.

## Verification

[Recorded checks](../evidence/124.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
