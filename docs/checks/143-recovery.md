# Stop recovery at the first unsafe boundary

A broken shared store, unavailable network and unsent edit require different next checks. Preserve the pending row across each stop.

## Expected result

Block a mismatched export and describe the next safe action after the environment is corrected. The main trace should print `verify-stores`. Run the unit suite for the control traces.

## Counterexample

Describing a failed export as an empty store invites an unsafe reset.

## Verification

[Recorded checks](../evidence/143.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
