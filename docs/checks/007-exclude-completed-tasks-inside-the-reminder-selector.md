# Exclude completed tasks inside the reminder selector

A mixed snapshot bypasses the open-task fetch predicate.

## Expected result

Pass a finished quiz directly to window and require zero entries even with a future deadline.

## Counterexample

Supply a completed task directly so the store predicate cannot hide it.

## Verification

[Recorded checks](../evidence/007.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
