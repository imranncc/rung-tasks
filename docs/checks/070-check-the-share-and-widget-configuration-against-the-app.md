# Check the share and widget configuration against the app

One wrong group strands extension writes. A changed activation rule can hide the share sheet.

## Expected result

Compare five source entitlements, extension point, text flag and 4/8/1 limits.

## Counterexample

Change the share group alone and expect the group assertion to fail.

## Verification

[Recorded checks](../evidence/070.txt) · [All decisions](README.md)

Compare generated and signed entitlements, then check attachment cancellation on a phone.
