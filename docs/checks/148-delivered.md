# Clear delivered alerts and future slots on completion

A removed pending request leaves the already delivered notification visible. Mirror cleanup only when the receiving copy changes.

## Expected result

Deliver a phone alert and complete locally. Check the receiving device before and after import. The main trace should print `0`. Run the unit suite for the control traces.

## Counterexample

Clearing only pending slots leaves the delivered count at one.

## Verification

[Recorded checks](../evidence/148.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
