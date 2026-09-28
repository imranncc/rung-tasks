# Restrict shared credential access to capture and app targets

The share extension needs the optional provider configuration. Widgets have no credential role.

## Expected result

Grant a widget the share extension access group and expect rejection.

## Counterexample

Only testing that the app can read a key permits excess widget access.

## Verification

[Recorded checks](../evidence/163.txt) · [All decisions](README.md)

The test mutates the parsed dictionary in memory. Review generated bundles and signed entitlements separately.
