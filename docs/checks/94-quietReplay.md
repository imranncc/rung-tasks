# Avoid rewriting unchanged tasks during import replay

Restamping an identical task makes it look newer than an offline edit. Compare once before writing.

## Expected result

Replay unchanged content and preserve its exact edit timestamp.

## Counterexample

Counting unchanged after writing still advances modifiedAt.

## Verification

[Recorded checks](../evidence/094.txt) · [All decisions](README.md)

Recheck with a signed disposable store.
