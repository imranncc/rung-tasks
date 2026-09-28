# Limit time-sensitive privileges to notification owners

A copied app profile can accidentally request alert privileges on a widget.

## Expected result

Give the iOS widget time-sensitive access.

## Counterexample

Checking only the app misses the additional grant.

## Verification

[Recorded checks](../evidence/164.txt) · [All decisions](README.md)

The test mutates the parsed dictionary in memory. Review generated bundles and signed entitlements separately.
