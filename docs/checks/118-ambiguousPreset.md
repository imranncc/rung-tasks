# Require a unique preset when applying a reminder proposal

Two devices can independently create presets with the same name. A proposal cannot choose between them.

## Expected result

Reject duplicate and missing names. Let explicit minutes bypass the name lookup.

## Counterexample

Taking the first candidate writes a schedule that depends on fetch order.

## Verification

[Recorded checks](../evidence/118.txt) · [All decisions](README.md)

Recheck with a signed disposable store.
