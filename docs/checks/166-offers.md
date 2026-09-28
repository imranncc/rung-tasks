# Bound share offers before loading attachments

The host advertises text, one URL, four files or eight images. A wider rule can offer an unsupported batch.

## Expected result

Increase the advertised image limit by one.

## Counterexample

Testing only a single image misses drift in the activation rule.

## Verification

[Recorded checks](../evidence/166.txt) · [All decisions](README.md)

The test mutates the parsed dictionary in memory. Review generated bundles and signed entitlements separately.
