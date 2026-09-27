# Reject a stale witness while the sender has a newer edit

A receiver still displaying the last export can pass a value comparison while the sender has an unsent edit.

## Expected result

Queue another sender edit and compare the prior receipt. The main trace should print `superseded`. Run the unit suite for the control traces.

## Counterexample

Checking only the exported number labels a stale view current.

## Verification

[Recorded checks](../evidence/158.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
