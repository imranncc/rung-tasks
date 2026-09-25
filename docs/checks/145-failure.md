# Summarize a rejected batch without retaining record text

Operational notes need grouped causes. Restrict the language to known categories and keep the failing device separate.

## Expected result

Count two schema errors and one quota error without storing any free-form value. The main trace should print `quota=1 schema=2`. Run the unit suite for the control traces.

## Counterexample

Mixing both devices inflates the originating failure count.

## Verification

[Recorded checks](../evidence/145.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
