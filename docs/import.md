# Deadline file

Read [the two-task example](../examples/observatory.json). Decode ImportFile with JSONDecoder, then call TaskImporter.apply with dryRun enabled and inspect problems and rejected rows. Use a separate in-memory store for previews. An apply can accept some rows while refusing others.

Use a tasks array with a unique title per row. Omit due for an undated task. Supply YYYY-MM-DD or YYYY-MM-DD HH:mm with a space and a 24-hour clock. Set defaultTimeZone to an IANA identifier. An unknown file zone aborts the import. A bad row zone falls back to the file zone with a warning.

Explicit reminders take precedence over ladder. Zero means the deadline itself. Negative offsets are dropped. The stored repeat form every:3:week advances three weeks. A repeat interval must be positive. Correct a row by reusing its normalized title. Changing a title can create a new task. Omitting a row leaves existing data in place.
