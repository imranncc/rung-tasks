# Follow a completion across surfaces

Run `swift test --jobs 4 --no-parallel --filter compareListAndWidget` on a Mac. It drives a ticket and a widget projection explicitly. It does not measure animation, permission prompts or WidgetKit refresh latency.

Use a separate signed development build and an empty test group for the observations below. Keep the [device sheet](../templates/device-check.md) private. Record each build separately. Stop if the store contains anything except fixtures, the app falls back to local storage or a provider would receive content.

| Action | Look for | Failure worth recording |
|---|---|---|
| Enter Dust shield one minute overdue, Mirror one minute before midnight, Battery at midnight and Draft without a date | Today includes the first two in deadline order | A different sidebar count, or Battery appearing a day early |
| Check Dust shield, undo immediately and check again | The second check gets its own list pause of about 700 ms | The first timer removes the second row |
| Repeat with Show Completed enabled in the widget | Mirror stays above the checked row. Inspect at 3.99 and 4 seconds in the test and time the actual redraw separately | A late refresh with a correct timeline is a scheduling observation |
| Tap plus twice with a return to the home screen between taps | One sheet per tap and no extra sheet on ordinary activation | A sidebar opens without a focused editor |
| Reopen a custom 15 and 60 minute preset at large text size | Both offsets and the saved name survive. Inspect the last visible line in every widget size | A missing checkmark with correct minutes suggests a name mismatch |

Repeat on a narrow Mac window and an iPhone where supported. With VoiceOver, verify the title and checked state are announced together. With Reduce Motion, verify that focus returns to a reachable row. Capture the first incorrect step and the previous state without including device or account identifiers.

## Share extension

Share fictional text, then a blank PNG and a one-page fictional PDF separately. Inspect the seeded note or attachment before submission. Close without sending and confirm no task was created. A file provider may supply a URL instead of bytes. Compare both paths with the same PDF and try an unreadable file. Record silent omissions. Do not infer success from extension dismissal. Provider-backed confirmation needs a separate approved setup.

The extension advertises text, one web URL, four files and eight images. These are activation rules. The reader tries PDF, image and file URL before plain text and web URL. The image path scales after decoding and the file URL path reads the file into memory. Neither guarantees a memory ceiling. Stop on memory warnings. The checked-in plist and entitlement test cannot prove the signing profile, real provider behavior or extension survival.

In a disposable group with one fictional prior conversation, share only whitespace or an unsupported attachment that yields no text. Expect a close action and a message that no readable content arrived. The prior conversation must stay hidden. Repeat with a readable image and no text. The image should open a fresh draft. Share a readable file together with one provider that returns no supported representation. Expect an incomplete-batch message and a close action before the store opens. Retry the readable item alone. A provider can return text as a fallback, so inspect the actual content before submission.

## Spoken actions

In both sizes turn on VoiceOver for the disposable test. Move from the plus button to an open row with a long title. Listen for Add task and Complete followed by the full title. Complete a one-time task with Show Completed enabled and listen for Reopen during the grace period. Repeat with a daily row. It should advance and remain open. A missing announcement or an inaccessible undo needs a separate device report.
