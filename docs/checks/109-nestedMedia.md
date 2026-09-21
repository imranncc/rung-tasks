# Strip embedded media from saved tool results

Removing only top-level attachments leaves nested tool content in the mirrored transcript. Preserve the tool reference.

## Expected result

Encode a fictional nested image and an image URL and recover the tool identifier without either payload.

## Counterexample

Removing the enclosing tool result loses the reference needed to resume.

## Verification

[Recorded checks](../evidence/109.txt) · [All decisions](README.md)

Review every new provider content type before enabling it.
