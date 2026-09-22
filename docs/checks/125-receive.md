# Require independent receipt on the opposite device

A sender can prove only that its own transaction exported. The receiver must read the same revision without overwriting its local work.

## Expected result

Receive the exact phone revision on Mac and compare a sender echo. The main trace should print `received`. Run the unit suite for the control traces.

## Counterexample

Matching the task without its revision accepts a stale receiver.

## Verification

[Recorded checks](../evidence/125.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
