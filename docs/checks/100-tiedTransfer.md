# Keep a sync failure until a later success arrives

Two terminal callbacks can carry an identical end time. A tie cannot prove recovery.

## Expected result

Replay a tied success then one a second later. Only the latter clears the failure.

## Counterexample

Last callback wins would let equal-time success reopen resend.

## Verification

[Recorded checks](../evidence/100.txt) · [All decisions](README.md)

Recheck with a signed disposable store.
