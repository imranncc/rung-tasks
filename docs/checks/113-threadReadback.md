# Read a sanitized conversation from a second SwiftData context

The reference counter and saved wire content must survive a context boundary without retaining image bytes.

## Expected result

Save an invented thread and retrieve its counter and sanitized payload from another reader.

## Counterexample

Inspect only the live object and a missing save goes unnoticed.

## Verification

[Recorded checks](../evidence/113.txt) · [All decisions](README.md)

Local persistence does not demonstrate cloud delivery or deletion.
