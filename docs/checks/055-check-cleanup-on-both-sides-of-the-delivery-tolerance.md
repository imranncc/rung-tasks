# Check cleanup on both sides of the delivery tolerance

An old occurrence should leave Notification Center without discarding a current reminder delivered slightly early.

## Expected result

Compare 60 and 61 seconds before the earliest rung and exercise the identifier fallback without metadata.

## Counterexample

Shift the tolerance by one second and compare the 60 and 61 second deliveries.

## Verification

[Recorded checks](../evidence/055.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
