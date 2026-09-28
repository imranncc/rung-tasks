# Check extension routing before opening the share sheet

A valid plist can still name the wrong extension point or principal class.

## Expected result

Swap the share entry point for the widget identifier.

## Counterexample

A matching build number cannot detect this routing error.

## Verification

[Recorded checks](../evidence/165.txt) · [All decisions](README.md)

The test mutates the parsed dictionary in memory. Review generated bundles and signed entitlements separately.
