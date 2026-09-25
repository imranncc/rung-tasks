# Keep unavailable queue readings out of progress comparisons

Queue observations may disappear when store internals change. Compare two actual readings and avoid a false zero.

## Expected result

Observe three records, lose access, then observe zero. Require a fresh baseline. The main trace should print `baseline`. Run the unit suite for the control traces.

## Counterexample

Treat missing as zero and the unavailable reading appears to drain three writes.

## Verification

[Recorded checks](../evidence/144.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
