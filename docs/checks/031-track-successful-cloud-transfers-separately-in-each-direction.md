# Track successful cloud transfers separately in each direction

A rejected phone export advanced Last sent and a subsequent import could clear the warning.

## Expected result

Fail an export, succeed on import and reload the ledger. Only a later successful export may clear its warning.

## Counterexample

Count a failed export as success and inspect the persisted send timestamp.

## Verification

[Recorded checks](../evidence/031.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
