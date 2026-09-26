# Evaluate completion fields in the selected environment

A successful production schema check can conceal a missing development column. Default unnamed traces to production.

## Expected result

Publish with only the matching development fields and compare a production-only schema. The main trace should print `exported`. Run the unit suite for the control traces.

## Counterexample

A fixed production lookup blocks the first write and allows the second.

## Verification

[Recorded checks](../evidence/155.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
