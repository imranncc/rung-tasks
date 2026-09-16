# Reject local deadlines inside the spring clock gap

Calendar can silently move a nonexistent 02:30 deadline forward an hour.

## Expected result

In Toronto on 8 March 2026 accept 01:30 and 03:30 while rejecting 02:30.

## Counterexample

Accept normalized 03:30 for an input of 02:30 during the spring gap.

## Verification

[Recorded checks](../evidence/021.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
