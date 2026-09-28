# Require preserved completion and reminder state after upgrade

Correct bundle versions can mask an empty fallback store, a duplicate or a missing timestamp. Check a fixed synthetic precondition after the target comparison.

## Expected result

Shuffle the two rows, erase the date, duplicate one owner and reintroduce a completed alert. Only the shuffle should pass.

## Counterexample

Checking just the row count misses a lost completion date and an extra pending alert.

## Verification

[Recorded checks](../evidence/183.txt) · [All decisions](README.md)

A signed in-place upgrade across actual versions still needs a disposable device and a recovery checkpoint.
