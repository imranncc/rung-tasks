# Resolve preset previews without guessing between case variants

The save path compares names case-insensitively. Match that convention in the proposal card and expose ambiguity as an empty preview.

## Expected result

Compare a unique mixed-case preset with two case variants.

## Counterexample

Literal lookup hides a valid preset. Taking the first match hides ambiguity.

## Verification

[Recorded checks](../evidence/117.txt) · [All decisions](README.md)

Recheck with a signed disposable store.
