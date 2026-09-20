# Reject a mistyped task zone instead of moving its deadline

Using the file zone for a misspelled override changes the represented instant.

## Expected result

Try an invalid override on a file with valid UTC and preserve the original row.

## Counterexample

Falling through to UTC silently assigns 09:00.

## Verification

[Recorded checks](../evidence/089.txt) · [All decisions](README.md)

Recheck with a signed disposable store.
