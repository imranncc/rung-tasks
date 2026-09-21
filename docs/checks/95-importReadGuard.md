# Stop imports when the existing inventory cannot be read

Treating a failed fetch as an empty inventory can create a second copy of every task.

## Expected result

Inspect the four reads before the first insert. This is a source-order guard.

## Counterexample

Restore an empty-array fallback and the structural check fails.

## Verification

[Recorded checks](../evidence/095.txt) · [All decisions](README.md)

Inject a failed fetch with a test store before relying on the runtime failure path.
