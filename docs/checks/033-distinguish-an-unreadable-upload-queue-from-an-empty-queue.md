# Distinguish an unreadable upload queue from an empty queue

Missing private metadata once looked like zero pending records.

## Expected result

Probe a missing file and an empty synthetic database, then compare counts before and after inserting a pending row.

## Counterexample

Probe a missing database and reject a reported count of zero.

## Verification

[Recorded checks](../evidence/033.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
