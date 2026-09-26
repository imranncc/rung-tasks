# Require a fresh trace when switching cloud stores

The replay uses a single remote namespace. Reusing it across environment changes can reveal the first store to another peer.

## Expected result

Pin the store before an edit and refuse switching the same device midstream. The main trace should print `configured`. Run the unit suite for the control traces.

## Counterexample

Relabeling a production record as development makes a false receipt possible.

## Verification

[Recorded checks](../evidence/157.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
