# Skip ambiguous task edits and deletions after confirmation

Choosing the first matching title can delete the wrong occurrence.

## Expected result

Apply exact and mixed-case requests to duplicate titles in memory. Both rows must survive. A distinct target must still update.

## Counterexample

Select the first duplicate by title and one ambiguous row changes.

## Verification

[Recorded checks](../evidence/023.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
