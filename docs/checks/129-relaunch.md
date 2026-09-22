# Keep queued writes across a simulated process restart

Restarting a process must preserve durable work but clear transient observation state. Serialize the fixture through JSON to expose tuple and key mistakes.

## Expected result

Restart after a local write, then export it and verify the opposite receiver. The main trace should print `received`. Run the unit suite for the control traces.

## Counterexample

Discard the outbox on process exit and the export has no matching write.

## Verification

[Recorded checks](../evidence/129.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
