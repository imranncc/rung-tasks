# Pin scheduled instants across travel and repeated hours

Local components without a zone can be reinterpreted after travel. Emit UTC calendar components.

## Expected result

Construct both occurrences of a repeated hour and recover two exact instants from request components.

## Counterexample

Omit the zone and the two local readings become indistinguishable.

## Verification

[Recorded checks](../evidence/102.txt) · [All decisions](README.md)

Compare actual delivery after changing a disposable device zone.
