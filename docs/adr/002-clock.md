# Preserve the requested wall time

A date-only import becomes 23:59 in its zone. For a timed row, convert the local components and read them back. Toronto skips 02:30 on 8 March 2026. Moving it to 03:30 would accept a different deadline. Reject that row and let the author correct it.

This costs a correction during the spring gap. The repeated autumn hour still relies on Calendar to choose an instant. Add an explicit offset field if the two occurrences must be distinguished. Do not infer an offset from the machine running the import.
