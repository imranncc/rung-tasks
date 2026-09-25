# Project future alarm slots from a fictional reminder ladder

A local write and a pending alert are different observations. Use whole-minute timestamps and deduplicate offsets before spending slots.

## Expected result

Project two timed tasks into a two-slot window with a repeated offset. The main trace should print `lens@660 lens@705`. Run the unit suite for the control traces.

## Counterexample

Counting duplicate offsets twice displaces the second reminder.

## Verification

[Recorded checks](../evidence/147.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
