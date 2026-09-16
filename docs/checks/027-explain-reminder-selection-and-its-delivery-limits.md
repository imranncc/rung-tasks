# Explain reminder selection and its delivery limits

A planned request can still be refused by the device.

## Expected result

Trace a duplicate and a tie through the selector. Confirm that only refresh contacts the system queue in this path.

## Counterexample

Assume a quota per task and the second observatory slot goes to the wrong task.

## Verification

[Recorded checks](../evidence/027.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
