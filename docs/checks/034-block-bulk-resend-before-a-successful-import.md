# Block bulk resend before a successful import

A stale device can overwrite edits from the other device by refreshing every modification time.

## Expected result

Neither a successful export nor a failed import unlocks resend. A clean receive permits it until another failure.

## Counterexample

Start with an export only and check that resend stays unavailable.

## Verification

[Recorded checks](../evidence/034.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
