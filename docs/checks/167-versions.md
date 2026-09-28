# Detect stale extension versions before generating a build

A widget plist from an earlier build can survive a manual version change.

## Expected result

Change the share build and keep the marketing versions identical.

## Counterexample

A marketing version comparison alone passes.

## Verification

[Recorded checks](../evidence/167.txt) · [All decisions](README.md)

The test mutates the parsed dictionary in memory. Review generated bundles and signed entitlements separately.
