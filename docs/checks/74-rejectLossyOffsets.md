# Reject durations that cannot represent a whole lead minute

Truncating seconds can move the only warning to the deadline. Keep the duration subset explicit.

## Expected result

Accept 120 seconds and a day plus hours. Reject repeated units, overflow and 30 seconds.

## Counterexample

Integer division alone accepts a half-minute and produces zero.

## Verification

[Recorded checks](../evidence/074.txt) · [All decisions](README.md)

Check the same path on an isolated signed build.
