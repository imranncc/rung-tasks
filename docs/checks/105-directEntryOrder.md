# Stabilize tied widget rows built outside the store loader

A screenshot fixture constructs entries directly. It should agree with the projected list when two deadlines tie.

## Expected result

Reverse two equal items and compare ordered identifiers.

## Counterexample

Sorting by date alone makes fixture order visible.

## Verification

[Recorded checks](../evidence/105.txt) · [All decisions](README.md)

Recheck with a signed disposable store.
