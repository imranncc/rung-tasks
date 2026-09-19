# Replay failed transfers across a restart and a late callback

A stale success after decoding could erase an unresolved failure.

## Expected result

Retain both failures through decoding. Recover receive alone before allowing a later send to unlock resend.

## Counterexample

Replay the older send success and reject a clean send lane.

## Verification

[Recorded checks](../evidence/068.txt) · [All decisions](README.md)

Observe import and export events separately on signed devices.
