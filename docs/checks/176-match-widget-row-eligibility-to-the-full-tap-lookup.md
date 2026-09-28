# Match widget row eligibility to the full tap lookup

The timeline fetched dated rows while the intent checked every task. A hidden duplicate could create a visible button that never worked.

## Expected result

Fetch one safe row beside a dated task with an undated twin. Separate the identities and fetch both dated rows again.

## Counterexample

Passing an already filtered list into the projector exposes the ambiguous button.

## Verification

[Recorded checks](../evidence/176.txt) · [All decisions](README.md)

Measure memory on extension hardware and verify actual refresh timing.
