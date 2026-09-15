# Reject blank or partially numeric deadline strings

Indexing an empty split can trap. Dropping nonnumeric fields can turn a malformed date into a valid one.

## Expected result

Reject whitespace, extra segments and bad minute tokens. Keep leap day valid.

## Counterexample

Allow a trailing date segment and an invalid row reaches storage.

## Verification

[Recorded checks](../evidence/020.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
