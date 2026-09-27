# Require a single shared app group across all five profiles

A diverging widget group hides the app store from the extension. Reject additional groups as well.

## Expected result

Load the example files and add a second group on the Mac widget.

## Counterexample

Testing containment would allow an extra group.

## Verification

[Recorded checks](../evidence/160.txt) · [All decisions](README.md)

The test mutates the parsed dictionary in memory. Review generated bundles and signed entitlements separately.
