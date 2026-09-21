# Check the exact boundary for automatic task removal

The small-store floor permits five removals. A sixth must stop the whole task batch.

## Expected result

Run with six equal tasks, add six more after repair, then verify seven survive.

## Counterexample

Using a strict less-than rejects the first batch while removing the guard loses the second.

## Verification

[Recorded checks](../evidence/115.txt) · [All decisions](README.md)

Decide whether automatic deletion of five rows in a small store is acceptable.
