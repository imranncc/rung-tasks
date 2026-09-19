# Compare task deadlines and board names without flattening them

Rounding instants loses precision and separators can occur inside titles or board names.

## Expected result

Keep two fractions of a second and both board assignments after a fresh read.

## Counterexample

Serialize title, due and board with a pipe and the two crafted board keys collide.

## Verification

[Recorded checks](../evidence/067.txt) · [All decisions](README.md)

Review whether close timestamps from independent devices should ever be merged.
