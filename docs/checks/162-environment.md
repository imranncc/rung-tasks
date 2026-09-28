# Keep the Mac widget on the development container

A Mac extension pointed at production can show different data with identical container names. Leave iOS environment selection to signing.

## Expected result

Switch only the Mac widget to production.

## Counterexample

Matching container names would hide the mismatch.

## Verification

[Recorded checks](../evidence/162.txt) · [All decisions](README.md)

The test mutates the parsed dictionary in memory. Review generated bundles and signed entitlements separately.
