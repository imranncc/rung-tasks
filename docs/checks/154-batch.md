# Expose partial share loss before submitting a draft

An unreadable share and an incomplete one need different feedback. This proposed diagnostic counts inputs and readable outputs without storing attachment names.

## Expected result

Load two items out of three and require review. Compare a completely empty handoff. The main trace should print `review-missing`. Run the unit suite for the control traces.

## Counterexample

The existing empty-only guard cannot detect a missing member of a nonempty batch.

## Verification

[Recorded checks](../evidence/154.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
