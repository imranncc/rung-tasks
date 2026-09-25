# Fetch only the newest revision when a peer reconnects

A phone may miss multiple exports. A new receive should use the current remote version without stepping through superseded edits.

## Expected result

Disconnect the Mac while two phone revisions export. Reconnect and compare the stored revision. The main trace should print `matched`. Run the unit suite for the control traces.

## Counterexample

Replaying the first missed revision leaves stale work on the receiving side.

## Verification

[Recorded checks](../evidence/137.txt) · [All decisions](README.md)

Collect a separate signed-device observation before applying this rule to real delivery.
