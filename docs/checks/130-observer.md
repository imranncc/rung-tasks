# Expose imports that precede observer startup

Saving before the monitor starts creates a local success without an export callback. Model the ordering explicitly.

## Expected result

Drain a pending write while the observer is absent, then attach it and drain again. The main trace should print `observer-absent`. Run the unit suite for the control traces.

## Counterexample

Treat a relaunch by itself as an export and a missed callback disappears.

## Verification

[Recorded checks](../evidence/130.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
