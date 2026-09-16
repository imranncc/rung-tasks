# When a reminder disappears

1. Start with the observatory test. If it fails, record the first different time, the toolchain and time zone. Stop before touching a device.
2. In a disposable signed build, confirm the task is open, due in the future and has an offset that still fires. Inspect the earliest 60 requests. Later candidates can return on refresh.
3. If selected but absent from pending requests, check notification authorization. Compare identifier, time and text. Refresh once after editing the synthetic title. Stop if unrelated requests would be cleared.
4. For a stale widget, compare group identifiers on both targets. Check for a local-only fallback and a CloudKit error separately. Preserve the store if counts diverge. Never delete it to force a sync.
5. For a bad import, keep the original file, test corrections in a new in-memory context and compare the report before applying. There is no automatic rollback for an approved batch. Restore a verified backup in a separate container before replacing any data.
