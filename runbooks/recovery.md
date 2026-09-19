# Decide what failed before retrying

Start with a fictional task and two isolated builds. Keep the last known good copy intact. Stop before deleting a store, changing an environment or touching every modification date.

| Observation | Next check | Stop condition |
|---|---|---|
| Widget is blank while the app has work | Compare signed groups, scope and due dates. Check for a failed shared open followed by local fallback | A local fallback can contain separate edits. Preserve both stores |
| Send fails while receive succeeds | Read the two timestamps and grouped error codes separately. Check completion field names and types in each environment | A later receive cannot clear a failed send |
| Queue estimate is unavailable | Verify the read-only probe against a disposable fixture | An unavailable table or column says nothing about outstanding work |
| Retry reports an export | Compare the exact task, completion flag, timestamp and upcoming alerts on the receiver | A successful unrelated export cannot prove receipt |
| Two copies disagree | Pause edits and compare occurrence, notes, offsets and completion markers on both sides | Do not toggle an ambiguous identifier or force a bulk resend |

Run `swift test --jobs 4 --no-parallel --filter retryAfterRestart` to replay an old successful callback after two failures. The receive lane recovers first. Resend remains blocked until the send lane also recovers. A clean ledger only satisfies a guard. It cannot prove freshness.

Reconciliation runs before a human can review every duplicate. It can also suppress a fetch or save error. Verify a fresh read before calling a repair durable. The task deletion threshold is the larger of five and one quarter of the fetched task count, rounded down. It does not protect board or tag merges. Reverting code cannot restore a deleted row. Test restoration into a different isolated store and compare relationships before considering replacement.

Continue with the [paired-device procedure](paired-sync.md) only after both stores and environments are identified.
