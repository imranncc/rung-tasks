# Stop claiming delivery when an export times out

A local save or an unrelated cloud event cannot confirm receipt on the phone.

## Expected result

Compare no response, failure and a later export. Cancelled waits must exit without spinning.

## Counterexample

Repeat the previous success timestamp and reject any new export claim.

## Verification

[Recorded checks](../evidence/035.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
