# Keep file URLs out of shared web link drafts

When a file cannot be decoded, the URL fallback can put its local path in the text draft. Only load file representations from disk and accept ordinary web URLs for typed link values.

## Expected result

Reject a local path, a custom scheme and a link with user information. Preserve a normal web link including its query.

## Counterexample

Sending absoluteString for every URL leaks a file location to the draft.

## Verification

[Recorded checks](../evidence/179.txt) · [All decisions](README.md)

Plain text is intentionally free form. Review typed text and links before sending to a provider.
