# Keep a disconnected retry from recommending a resend

A previous successful import says nothing about reachability after a disconnect.

## Expected result

Compare a cached import before and after reconnection. The main trace should print `offline`. Run the unit suite for the control traces.

## Counterexample

A cached success alone permits a premature retry.

## Verification

[Recorded checks](../evidence/159.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
