# Exclude conflicting request identities from the alarm window

A shared notification identifier can route an action to the wrong open task. Repeated references to the same instance are safe.

## Expected result

Pass two references to A, two distinct B rows, a blank and a delimited identifier. Only A remains.

## Counterexample

Deduplicating by request string alone leaves an arbitrary B.

## Verification

[Recorded checks](../evidence/104.txt) · [All decisions](README.md)

Review missed reminder risk for unresolved conflicts. The refresh fetch only includes open tasks.
