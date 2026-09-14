# Open a shared task schema and repair duplicate collections

A second seed can leave tasks linked to discarded lists.

## Expected result

Seed twice in memory, check relationship transfer and run repair again without changing the result.

## Counterexample

Delete the second board before moving its tasks and the cascade removes work.

## Verification

[Recorded checks](../evidence/005.txt) · [All decisions](README.md)

Retest with a second locale and a clean development store.
