# Move a ladder to the next occurrence without stale notices

A recurring task stays open when completed. Move the original minute offsets to a later deadline and clear notices about the previous one.

## Expected result

Move two rungs forward and verify that the old occurrence has no delivered notice. The main trace should print `dome@250 dome@300`. Run the unit suite for the control traces.

## Counterexample

Accepting an equal deadline repeats an occurrence forever.

## Verification

[Recorded checks](../evidence/150.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
