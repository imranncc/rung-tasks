# Phone and Mac acceptance test

Use disposable development accounts and fictional tasks. Compare the container, environment and signed group on both targets. The [schema example](../examples/schema.json) is a two-field teaching fixture. Review the actual Development and Production schema separately. Stop if the optional timestamp is absent or typed differently.

1. Record both builds, OS versions, notification permissions and last successful import and export on each device. Start with a fresh fictional task named Dome A on the Mac. Set a deadline and two alerts.
2. Wait for the phone to show the same deadline and two offsets. A successful Mac export alone does not pass this step.
3. Complete Dome A on the phone. Confirm that the Mac records both completion and its timestamp for the same task. Verify that no pending or delivered alert remains for that occurrence on either device.
4. Undo on the Mac. Confirm the phone restores the open task and only future reminders. Repeat from the widget with Show Completed both ways.
5. Disconnect the phone, change a second task on the Mac and reconnect. Record direction, elapsed time, queue availability and any error codes. Keep the case open if either receiver remains stale.

Stop before bulk resend, store removal or a schema deployment. Preserve both copies. A failed export and a successful import can coexist. Do not use a real account database in a simulator.
