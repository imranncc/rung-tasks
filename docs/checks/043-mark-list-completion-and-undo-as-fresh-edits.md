# Mark list completion and undo as fresh edits

The widget updated modifiedAt but the list could leave the previous timestamp in place.

## Expected result

Check that both toggle paths stamp modifiedAt before saving. Verify propagation on a signed device separately.

## Counterexample

Undo without changing modifiedAt and compare the stale edit stamp.

## Verification

[Recorded checks](../evidence/043.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
