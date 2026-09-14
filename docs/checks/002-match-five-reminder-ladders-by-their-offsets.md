# Match five reminder ladders by their offsets

A saved selection must survive offset reordering.

## Expected result

Compare every fixture with its expected preset and reverse the quiz offsets.

## Counterexample

Match a ladder by array position and reversing the quiz offsets loses its name.

## Verification

[Recorded checks](../evidence/002.txt) · [All decisions](README.md)

Retest with a second locale and a clean development store.
