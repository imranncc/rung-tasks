# Reproduce a completion rejected by a flag-only schema

A completion carries a timestamp. A failed export must leave the local write queued and the receiver unchanged.

## Expected result

Attempt a phone completion before adding the missing field and check queue depth after rejection. The main trace should print `partial-failure`. Run the unit suite for the control traces.

## Counterexample

A normal task export passes even with the missing field. Exercising that path alone misses the failure.

## Verification

[Recorded checks](../evidence/132.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
