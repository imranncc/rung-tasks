# Restore original edit dates when a resend cannot save

The next unrelated save could otherwise publish timestamps from a failed repair. Restore only the fields this operation changed.

## Expected result

Inject a write failure with two different dates. Preserve an unrelated edit, then commit both timestamps successfully.

## Counterexample

Rolling back the entire context risks discarding an unrelated title edit. Restoring one shared date loses ordering.

## Verification

[Recorded checks](../evidence/173.txt) · [All decisions](README.md)

An injected closure models a thrown save. Disk exhaustion and remote retries require separate checks.
