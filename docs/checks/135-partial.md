# Recover a rejected completion without replaying its sibling

A partial batch can leave one task queued even while its neighbour exports. Correct the field and resend just the outstanding row.

## Expected result

Start with a missing date field, publish two tasks and compare the queue before and after the fix. The main trace should print `partial`. Run the unit suite for the control traces.

## Counterexample

Treating the batch as atomic either loses the rejected row or duplicates the successful one.

## Verification

[Recorded checks](../evidence/135.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
