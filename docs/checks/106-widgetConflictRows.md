# Reserve widget space for tasks with a usable checkbox

Duplicate row IDs break view identity and the tap handler refuses them. Retain the total to reflect unresolved work.

## Expected result

Fit one row after two colliding IDs. Display the unique row and retain all three in the count.

## Counterexample

Limit before checking identity and a disabled row occupies the only slot.

## Verification

[Recorded checks](../evidence/106.txt) · [All decisions](README.md)

Review the count discrepancy and offer a conflict list before distribution.
