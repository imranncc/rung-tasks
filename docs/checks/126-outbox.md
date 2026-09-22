# Report unsent work separately on each device

A single export should release only its own queue entry. A zero count says nothing about delivery.

## Expected result

Save on both sides, export one side and inspect the other outbox. The main trace should print `1`. Run the unit suite for the control traces.

## Counterexample

Use one global pending count and the sender cannot distinguish its own empty outbox.

## Verification

[Recorded checks](../evidence/126.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
