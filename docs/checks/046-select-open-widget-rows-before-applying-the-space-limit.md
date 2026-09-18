# Select open widget rows before applying the space limit

A completed task in the first slot could hide an open deadline.

## Expected result

Pass an unsorted snapshot with an earlier checked item. Show an open row first and count all open rows even at zero capacity.

## Counterexample

Limit rows before moving completed items and a checked task takes an open slot.

## Verification

[Recorded checks](../evidence/046.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
