# Trace a completed task

Use Python 3.10 or later from the repository root. No network, packages, credentials or simulator are required.

    python3 -B tools/replay.py examples/traces/blocked_completion.json
    python3 -B tools/replay.py examples/traces/undo.json
    python3 -B tools/review.py

Open [undo](../examples/traces/undo.json). Read the event rows in order. The phone saves lens at revision 1 and completes it at revision 2 with stamp 100. After both fields exist, the Mac receives 2, reopens the task and sends 3. The phone must read 3 as open with stamp 0. The final word should be `verified`. In a scratch copy change that last zero to 100. Expect `mismatch` and a nonzero exit. The directory review also checks every control.

## Make a smaller example

Each JSON object has an events array, a final expect value and controls with their own events and expect. Use one to 256 ordered operations per run. Each row starts with the operation name. See the decorators in [the interpreter](../tools/replay.py) for argument order. Use phone or mac and lens, dome or chart. Integers are bounded nonnegative counters. Revisions start at one. Use a fresh trace per environment. Unspecified stores assume a shared production model.

| Question | Fixture | What to inspect |
|---|---|---|
| Did the watcher restart? | [observer](../examples/traces/observer.json) | Reopening and attaching a watcher are separate events. |
| Did an unrelated item succeed? | [partial](../examples/traces/partial.json) | Inspect the remaining outbox after the batch. |
| Did two writers edit independently? | [simultaneous](../examples/traces/simultaneous.json) | Preserve both revisions. |
| Is the receipt current? | [receipt](../examples/traces/receipt.json) | Compare a newer sender edit with an unrelated edit. |
| Was the banner removed? | [delivered](../examples/traces/delivered.json) | Inspect delivered and pending states separately. |

For real devices follow the [paired checklist](paired-sync.md). Stop if the account scope, environment, checkpoint or queue evidence is unknown. Do not reset either store to force agreement.
