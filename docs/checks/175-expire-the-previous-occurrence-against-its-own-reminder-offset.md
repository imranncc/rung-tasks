# Expire the previous occurrence against its own reminder offset

A two-day lead overlaps a daily recurrence. The first alert in the next window can predate yesterday’s final reminder.

## Expected result

Roll once and compare yesterday’s one-hour banner with the two-day banner for the new occurrence. Include both sides of the grace boundary.

## Counterexample

Using the earliest offset retains the stale one-hour alert for another day.

## Verification

[Recorded checks](../evidence/175.txt) · [All decisions](README.md)

Check real delayed notification timestamps on a signed device.
