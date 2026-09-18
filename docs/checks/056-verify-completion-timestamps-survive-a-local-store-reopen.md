# Verify completion timestamps survive a local store reopen

In-memory observations miss failures at the disk boundary.

## Expected result

Close a disposable file-backed store with cloud disabled. Reopen it and compare both the flag and the precise completion time.

## Counterexample

Read the original context again and an unsaved marker can masquerade as persistence.

## Verification

[Recorded checks](../evidence/056.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
