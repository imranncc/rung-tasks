# Flag independent edits made from a shared checkpoint

A higher local counter cannot by itself settle two offline edits. Compare what each side had actually seen.

## Expected result

Branch after a shared read and compare an ordered handoff with concurrent work. The main trace should print `diverged`. Run the unit suite for the control traces.

## Counterexample

Choosing the numerically larger revision erases an independent edit.

## Verification

[Recorded checks](../evidence/127.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
