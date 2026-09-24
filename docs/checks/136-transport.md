# Hold writes while connectivity is unavailable

The offline phone can save a change without transmitting it. A manual retry cannot substitute for connectivity.

## Expected result

Take the sender offline with a pending edit. Reconnect and deliver the same revision. The main trace should print `offline`. Run the unit suite for the control traces.

## Counterexample

Let a background drain bypass the network fault and the receiver sees work too soon.

## Verification

[Recorded checks](../evidence/136.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
