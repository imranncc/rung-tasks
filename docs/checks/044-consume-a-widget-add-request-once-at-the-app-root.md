# Consume a widget add request once at the app root

When the sidebar opens first, a list-only listener misses the request.

## Expected result

With isolated defaults, a second activation cannot reopen the sheet until a new request arrives.

## Counterexample

Activate the root twice after a single request and count the extra sheet.

## Verification

[Recorded checks](../evidence/044.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
