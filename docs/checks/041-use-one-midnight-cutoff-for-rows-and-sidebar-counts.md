# Use one midnight cutoff for rows and sidebar counts

A final fractional second can fall after 23:59:59 and before midnight.

## Expected result

Include the last half-second and reject midnight itself across the seven-day boundary.

## Counterexample

Include midnight and the next day leaks into both counts.

## Verification

[Recorded checks](../evidence/041.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
