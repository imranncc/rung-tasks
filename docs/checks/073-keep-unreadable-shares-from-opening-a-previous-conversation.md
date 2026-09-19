# Keep unreadable shares from opening a previous conversation

The assistant restores the latest thread when the seed is empty. Reject a completely unreadable share before opening storage.

## Expected result

Reject empty input and whitespace. Permit readable text and a single attachment without text.

## Counterexample

Restore the newest conversation on an empty share and inspect the unintended prior draft.

## Verification

[Recorded checks](../evidence/073.txt) · [All decisions](README.md)

On iOS verify the old thread stays hidden and check partial attachment loss separately.
