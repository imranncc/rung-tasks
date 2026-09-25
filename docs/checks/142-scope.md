# Diagnose local fallback separately from a cloud mismatch

A missing group can isolate the app and extension on one device. A wrong environment breaks communication between devices instead.

## Expected result

Compare a local-only phone with unlike cloud environments, then with a compatible pair. The main trace should print `isolated`. Run the unit suite for the control traces.

## Counterexample

Matching the container name alone hides a local fallback.

## Verification

[Recorded checks](../evidence/142.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
