# Trace independent completion delays across the list and widget

A dismissed list ticket must leave widget expiry independent.

## Expected result

Compare hiding, ordering, 3.99 and 4 seconds, then restore the overdue row.

## Counterexample

Tie widget expiry to the list ticket and the 3.99 second check loses Dust shield.

## Verification

[Recorded checks](../evidence/071.txt) · [All decisions](README.md)

Measure focus, motion, truncation and refresh latency on devices.
