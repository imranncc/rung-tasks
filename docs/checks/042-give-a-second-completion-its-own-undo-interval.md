# Give a second completion its own undo interval

Tick, undo and tick again within 700 ms let the first timer remove the row too soon.

## Expected result

Expire the first ticket after a second tap. The new ticket must survive until its own timeout.

## Counterexample

Expire the older ticket after a second completion and inspect the newer ticket.

## Verification

[Recorded checks](../evidence/042.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
