# Compare completion field types across the two environments

A flag-only inventory misses the optional timestamp that appears on completion. Keep development and production independent.

## Expected result

Declare the date in development and inspect production before and after promotion. The main trace should print `check-stamp`. Run the unit suite for the control traces.

## Counterexample

Treat the existence of a field name as proof of the correct type.

## Verification

[Recorded checks](../evidence/131.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
