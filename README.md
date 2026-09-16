# Rung

I built Rung because I was paying for TickTick and wanted to stop paying a subscription for my own task list. I wanted the parts I used every day on my iPhone and Mac, with more control over how they worked. I started with reminders. A deadline might need a nudge two days out, another the night before and one an hour before it was due. I wanted to choose that whole sequence once.

I call those sequences **ladders**. I can save my own, change one task without changing its preset, and check the next deadline from a widget. My calendar handles where I need to be. Rung handles what I need to finish.

The iPhone and Mac apps share SwiftData models. CloudKit can mirror changes between signed installs. The assistant is optional. You can run the examples without a provider, credentials or a live account.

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
