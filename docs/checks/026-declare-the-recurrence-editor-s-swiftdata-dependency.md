# Declare the recurrence editor’s SwiftData dependency

The compiler warned that the editor used ModelContext through another module.

## Expected result

Compile both native destinations and check for the ModelContext diagnostic.

## Counterexample

Omit the explicit import and inspect the editor diagnostic even if SwiftPM passes.

## Verification

[Recorded checks](../evidence/026.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
