# Wait through failed imports before seeding local defaults

A failed event could release the startup wait while the remote store was still arriving.

## Expected result

Ignore exports, failed imports and unfinished events. Keep the existing eight-second escape hatch.

## Counterexample

Send a failed import before the successful one and detect premature seeding.

## Verification

[Recorded checks](../evidence/036.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
