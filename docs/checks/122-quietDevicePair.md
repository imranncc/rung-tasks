# Replay a phone completion across two independent local stores

Two contexts on one store can appear synchronized without crossing a transport boundary. Use separate containers and explicitly copy the two markers.

## Expected result

Verify the peer starts empty and its toggle leaves the first store open. Copy the completion, refetch and require no future alerts.

## Counterexample

Sharing a container invalidates the empty-peer check. Omitting the stamp fails the final comparison.

## Verification

[Recorded checks](../evidence/122.txt) · [All decisions](README.md)

The copy is manual in the fixture. It exercises no cloud transport.
