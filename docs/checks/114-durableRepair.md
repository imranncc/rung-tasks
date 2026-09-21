# Verify board repair and inverse links after reopening the file

An in-memory move can hide a missing save or a cascade deletion.

## Expected result

Reopen the local store and require both rows to point at one survivor. Run repair again.

## Counterexample

Deleting the losing board before moving its child loses a task.

## Verification

[Recorded checks](../evidence/114.txt) · [All decisions](README.md)

Exercise a populated older model separately before claiming migration support.
