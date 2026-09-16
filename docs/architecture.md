# From deadline to delivery

```text
Editor ────────┐
TaskImporter ──┼─→ SwiftData → open tasks → window → refresh → system queue
ChangeApplier ─┘        ↑           └──→ widget snapshot → completion intent
                   Reconcile
```

The app owns the context. Shared code defines the schema and the group identifier used by the extensions. A missing group can leave the app on a local store. Cloud sync is separate from sharing a container on one device. A successful local edit proves neither form of sharing.

A ladder stores offsets in whole minutes before a deadline. A recurring completion advances the date. A one-off completion retires the row. Schedule questions compete for the same slots as alerts. A completed task contributes neither. The widget reads a separate snapshot, so its row count need not equal the request count.

The selector takes a clock and a budget. It orders future requests by fire date, breaks ties by identifier, drops duplicate identifiers and takes the first 60 by default. Refresh compares pending requests with current times and text. A matching count alone can hide stale titles.

The assistant stages suggestions. Review the selected cards before applying them. ChangeApplier looks for an exact title, then a case-insensitive match, then a unique prefix. Multiple matches at the same level stop that edit. The importer matches normalized titles independently. Avoid feeding a store with ambiguous titles into a bulk correction.

Read [the import contract](import.md), [selection decision](adr/001-window.md) and [input decision](adr/002-clock.md).
