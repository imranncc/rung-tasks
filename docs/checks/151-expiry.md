# Compare successive widget expiry events with the list pause

The app uses 700 milliseconds for list feedback. The widget gives each checked item four seconds. Measure each deadline independently.

## Expected result

Complete two rows one second apart and inspect the widget at four seconds. The main trace should print `chart`. Run the unit suite for the control traces.

## Counterexample

Removing both rows at the earliest expiry shortens the second interval.

## Verification

[Recorded checks](../evidence/151.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
