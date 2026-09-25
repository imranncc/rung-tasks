# Separate resend eligibility from evidence of freshness

The app requires an import and clean directions before bulk resend. The drill adds a separate conflict review without performing any rewrite.

## Expected result

Compare a clean receive with an unseen edit and a failed export. The main trace should print `review-conflict`. Run the unit suite for the control traces.

## Counterexample

A valid import alone cannot settle an outstanding conflict.

## Verification

[Recorded checks](../evidence/139.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
