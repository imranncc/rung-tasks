# Limit attachment cleanup to orphaned regular files

A directory sweep can remove unrelated files. Check ownership and file type before pruning.

## Expected result

Use a disposable folder with one orphan, one referenced chip, an unrelated file and a directory. Remove only the orphan.

## Counterexample

Deleting every unreferenced name also removes the unrelated file and directory.

## Verification

[Recorded checks](../evidence/112.txt) · [All decisions](README.md)

Verify conversation fetch completeness before invoking cleanup on a signed build.
