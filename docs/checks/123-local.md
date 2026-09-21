# Track a local write without claiming an upload

An import can appear locally while the mirroring observer is still starting. Use a device, task and positive revision to identify the write.

## Expected result

Record the first phone edit and then try a lower revision. The main trace should print `local-only`. Run the unit suite for the control traces.

## Counterexample

Accept a Boolean or a zero as a revision and a malformed fixture looks like progress.

## Verification

[Recorded checks](../evidence/123.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
