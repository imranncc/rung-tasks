# Sanitize older attachment blocks when resuming a thread

Old saved messages can bypass a newer write-time filter on reopen.

## Expected result

Decode a raw legacy document and check that the prior payload is absent.

## Counterexample

Use the encoder before testing and the test misses the legacy path.

## Verification

[Recorded checks](../evidence/110.txt) · [All decisions](README.md)

No automatic rewrite of previously synced messages is attempted.
