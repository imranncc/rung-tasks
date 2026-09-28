# Check both defaults scopes in the privacy manifest

The app uses its own defaults and a shared suite. Retain both recorded reasons when editing the manifest.

## Expected result

Remove the group reason from a copy of the declaration.

## Counterexample

A category-only check passes with an incomplete reason list.

## Verification

[Recorded checks](../evidence/168.txt) · [All decisions](README.md)

The test mutates the parsed dictionary in memory. Review generated bundles and signed entitlements separately.
