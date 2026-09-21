# Mark import results unconfirmed when the local save fails

Suppressing save errors makes an unsuccessful local write look exported. Keep edits available for inspection.

## Expected result

Verify a successful commit in a second context and inspect the error branch for unconfirmed results.

## Counterexample

Swallowing the save error leaves successful creation counts in the report.

## Verification

[Recorded checks](../evidence/121.txt) · [All decisions](README.md)

The success path ran against SwiftData. Failure injection and rollback policy still need review.
