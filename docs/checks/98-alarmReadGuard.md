# Preserve scheduled alerts when the refresh fetch fails

An unavailable store is not evidence that all work is complete.

## Expected result

Check that fetch errors escape the helper and return before notification removal.

## Counterexample

Turn a failed read into an empty list and every pending request becomes stale.

## Verification

[Recorded checks](../evidence/098.txt) · [All decisions](README.md)

Source guard only. Inject an unavailable store on a disposable phone and compare pending requests.
