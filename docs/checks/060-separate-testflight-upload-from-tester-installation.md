# Separate TestFlight upload from tester installation

Validation, upload, processing and installation answer different questions.

## Expected result

Reject a missing assignment or a string in place of a Boolean. The sample stops at processed.

## Counterexample

Use the string false as an installation flag and reject truthiness.

## Verification

[Recorded checks](../evidence/060.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
