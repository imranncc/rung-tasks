# Merge the schema fixture with local persistence checks

A field present in one store can still be missing from a deployment.

## Expected result

Verify the offline schema example and file-backed reopen independently. Neither tests a live container.

## Counterexample

Use a passing local reopen to accept a missing Production field.

## Verification

[Recorded checks](../evidence/058.txt) · [All decisions](README.md)

Check delivery and signed integrations separately.
