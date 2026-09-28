# Verify recurrence and alert identity after a cold store reopen

A calendar rollover that works in memory may lose its zone or its offsets during persistence. Advance across the autumn clock change and reconstruct the window after closing the store.

## Expected result

Persist an open daily task after its 25-hour transition. Reopen the file and compare identity, zone, markers and the exact next alert.

## Counterexample

Adding 86400 seconds produces a local hour shift. Persisting a completion flag removes the alert.

## Verification

[Recorded checks](../evidence/181.txt) · [All decisions](README.md)

The file uses the current schema twice. This does not exercise an older production schema or background delivery.
