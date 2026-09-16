# Require a positive interval in stored repeat rules

A zero interval can keep a completed task on its old deadline.

## Expected result

Reject zero, negative and empty components while round-tripping a three-week rule.

## Counterexample

Accept a zero interval and completion can return the same due date.

## Verification

[Recorded checks](../evidence/022.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
