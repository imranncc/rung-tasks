# Recognize only app-owned attachment filenames on restore

A synced chip stores a file reference while its bytes remain local. Restrict lookup to the names the writer creates.

## Expected result

Accept UUID image and PDF names. Reject arbitrary document names, nested paths and temporary files.

## Counterexample

Testing only the extension treats unrelated files as attachment bytes.

## Verification

[Recorded checks](../evidence/111.txt) · [All decisions](README.md)

Check legacy naming conventions before distributing the reader.
