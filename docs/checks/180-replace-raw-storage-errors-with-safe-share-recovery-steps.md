# Replace raw storage errors with safe share recovery steps

A storage exception can include file paths and internal diagnostics. Distinguish full storage without interpolating an error description.

## Expected result

Inject an out-of-space error and a different domain with the same numeric code. Confirm neither reveals a fictional file path.

## Counterexample

Matching only the error code recommends freeing space for an unrelated failure.

## Verification

[Recorded checks](../evidence/180.txt) · [All decisions](README.md)

Check wrapping and VoiceOver announcements with a long system text size.
