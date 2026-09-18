# Expire successive widget completions in the same timeline

Two quick checks left the second row waiting on a discretionary reload.

## Expected result

Complete two rows one second apart. At four and five seconds retain one and then zero rows. Reject nonadvancing loads.

## Counterexample

Expire every checked row at the first wake and the second loses one second.

## Verification

[Recorded checks](../evidence/049.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
