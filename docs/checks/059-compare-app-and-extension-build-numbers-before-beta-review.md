# Compare app and extension build numbers before beta review

A working Mac build does not guarantee that both iOS extensions belong to the same archive.

## Expected result

Change either extension from 42 to 41. The offline comparison must fail.

## Counterexample

Change only the share build and check for an unintended match.

## Verification

[Recorded checks](../evidence/059.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
