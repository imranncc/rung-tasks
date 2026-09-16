# Normalize custom reminder offsets when saving a draft

A repeated offset inflated the summary and an invalid negative offset became an on-time alert.

## Expected result

Apply duplicate and negative offsets. Remove the label when no valid minute remains.

## Counterexample

Leave an invalid offset as the only entry and check that no preset name survives.

## Verification

[Recorded checks](../evidence/038.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
