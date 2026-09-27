# Check cloud container access on each extension

Sharing the app group does not grant access to the cloud container.

## Expected result

Remove CloudKit from the share extension while retaining its group.

## Counterexample

An identifier-only check misses a removed service.

## Verification

[Recorded checks](../evidence/161.txt) · [All decisions](README.md)

The test mutates the parsed dictionary in memory. Review generated bundles and signed entitlements separately.
