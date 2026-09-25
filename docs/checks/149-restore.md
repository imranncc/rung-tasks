# Restore only future alerts after a cross-device undo

Completing a row suppresses its ladder. Undo must restore the remaining slots without recreating previous deliveries.

## Expected result

Undo on Mac after the first phone alarm has fired and project the next phone window. The main trace should print `lens@150`. Run the unit suite for the control traces.

## Counterexample

Re-enqueue the whole ladder and the old 100-minute notice fires again.

## Verification

[Recorded checks](../evidence/149.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
