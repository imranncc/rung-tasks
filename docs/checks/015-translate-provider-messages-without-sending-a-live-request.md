# Translate provider messages without sending a live request

Tool responses and attachment blocks use different wire formats.

## Expected result

Check both provider shapes and reject an unrelated key prefix using synthetic strings.

## Counterexample

Treat any nonempty string as a provider key and the fabricated unknown prefix selects a vendor.

## Verification

[Recorded checks](../evidence/015.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
