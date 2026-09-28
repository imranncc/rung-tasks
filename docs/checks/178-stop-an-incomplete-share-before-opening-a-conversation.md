# Stop an incomplete share before opening a conversation

A readable image can mask an unreadable second provider. Count providers once each, including text fallback. Require a complete batch before opening storage.

## Expected result

Compare three of three, two of three, zero and inconsistent counts. The mixed batch should ask for a separate retry.

## Counterexample

An empty-only check launches an apparently complete draft when one attachment is missing.

## Verification

[Recorded checks](../evidence/178.txt) · [All decisions](README.md)

Use an iOS host with a failing item provider to check actual callbacks. No partial submission or bypass is offered.
