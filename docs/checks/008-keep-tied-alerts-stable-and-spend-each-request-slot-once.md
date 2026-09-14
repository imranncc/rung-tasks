# Keep tied alerts stable and spend each request slot once

Fetch order can change the last slot. Duplicate offsets can crowd out another task.

## Expected result

Reverse a tie, repeat a task, then try zero and negative budgets. Keep the same two unique requests.

## Counterexample

Spend the last slot twice on one request ID and the second unique alert vanishes.

## Verification

[Recorded checks](../evidence/008.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
