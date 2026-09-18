# Flag missing completion fields in a schema comparison

A phone-only write exposed a field missing from the deployed schema.

## Expected result

Remove the timestamp from a synthetic Production inventory and require a specific failure. Check type drift separately.

## Counterexample

Give the timestamp a STRING type while keeping its name.

## Verification

[Recorded checks](../evidence/057.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
