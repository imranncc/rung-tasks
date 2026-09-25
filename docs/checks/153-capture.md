# Consume a widget capture request once across activations

Opening the root twice should not reopen an editor unless a new request has arrived. The request survives a simulated cold start.

## Expected result

Queue capture, restart, activate twice and check a second request separately. The main trace should print `no-sheet`. Run the unit suite for the control traces.

## Counterexample

Treating activation as a request opens an empty sheet every time.

## Verification

[Recorded checks](../evidence/153.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
