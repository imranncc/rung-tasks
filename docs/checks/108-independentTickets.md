# Keep simultaneous list animations independent by task

A second completion in the same section should not cancel the first row’s undo interval.

## Expected result

Exchange tickets across two rows and undo only the first.

## Counterexample

A single shared timer removes the other row.

## Verification

[Recorded checks](../evidence/108.txt) · [All decisions](README.md)

Check list focus and reduced motion on a small screen.
