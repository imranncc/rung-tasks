# Validate recurrence before creating an implicit course

Rejected rows used to leave an empty course in the next sidebar.

## Expected result

Import a new course with invalid recurrence and count zero tags.

## Counterexample

Creating the tag first leaks an unused group even when no task is saved.

## Verification

[Recorded checks](../evidence/090.txt) · [All decisions](README.md)

Recheck with a signed disposable store.
