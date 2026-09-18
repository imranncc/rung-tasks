# Refuse an ambiguous widget toggle during reconciliation

Two incoming copies of a UID can make the first match arbitrary.

## Expected result

Insert two rows under one UID and require neither to change before repair.

## Counterexample

Select the first of two identical IDs and inspect the changed row.

## Verification

[Recorded checks](../evidence/050.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
