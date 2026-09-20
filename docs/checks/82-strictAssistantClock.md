# Use the import clock rules when reading proposed dates

Separate date parsers disagreed on malformed and nonexistent wall times.

## Expected result

Compare the Toronto gap with a valid 03:30 and reject incomplete minutes.

## Counterexample

A permissive formatter accepts unpadded hours and minutes.

## Verification

[Recorded checks](../evidence/082.txt) · [All decisions](README.md)

Recheck with a signed disposable store.
