# Rung

Give a task a ladder of alerts, then let the nearest upcoming reminders fill a shared window. Complete a task and the next requests take its place. Rung includes a SwiftData app, widget, iOS share extension and optional assistant.

## Try it in memory

Use a Mac running macOS 15 or newer with full Xcode and Swift 6. From this directory run the following in a disposable copy.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test --jobs 4 --no-parallel --filter observatoryReplay
```

At 10:00 UTC the [fixture](examples/observatory.json) schedules two fictional observatory tasks. The test imports it twice, keeps two tasks, then gives the scheduler two slots. It completes Open dome and asks for the same window again.

| Slot | Before completion | After completion |
|---|---|---|
| 1 | 11:00 Open dome | 12:00 Align lens |
| 2 | 11:45 Open dome | 12:30 Align lens |

Change the first offset from 60 to 30 in a scratch copy. The first expected time should fail. Restore the file before the full run.

## Check the rest

```sh
swift test --jobs 4 --no-parallel
xcodegen generate
```

XcodeGen is needed only for the second command. Open Rung.xcodeproj and select the Rung scheme. Use a separate development team configuration, development container and matching group identifiers before device work. Replace the example identifiers in the configuration and shared code together. Icons and provisioning profiles are excluded. The Swift tests run through the package.

## Follow the data

Read [the architecture](docs/architecture.md) and [deadline file contract](docs/import.md). For a missed reminder, use [the diagnosis guide](runbooks/diagnosis.md). Check [privacy boundaries](SECURITY.md) before using an assistant, share sheet or cloud account.

The walkthrough calculates requests in memory. Delivery, extension refresh, speech recognition and cross-device sync need separate checks. The app limits the planned window to 60. A long ladder can occupy several slots. Repeated local times in autumn remain ambiguous.

[Browse individual decisions and recorded checks](docs/checks/README.md)
