# Spend one slot per request

Take two tasks with the same fire time, identifiers a and b and room for one. Sorting only by time makes the result depend on fetch order. Giving each task a quota would reserve space for a later task while an earlier alert waits.

Use a global order by instant and identifier. Deduplicate before limiting. A single task can occupy every slot. The selector sorts all candidates and allocates a set of request identifiers. Reconsider a bounded heap only after a large-store measurement shows refresh latency matters. Preserve the reversed-input and duplicate tests in WindowOrder.swift.
