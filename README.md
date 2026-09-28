# Rung

I built Rung because I was paying for TickTick and wanted to stop paying a subscription for my own task list. I wanted the parts I used every day on my iPhone and Mac, with more control over how they worked. I started with reminders. A deadline might need a nudge two days out, another the night before and one an hour before it was due. I wanted to choose that whole sequence once.

I call those sequences **ladders**. I can save my own, change one task without changing its preset, and check the next deadline from a widget. My calendar handles where I need to be. Rung handles what I need to finish.

The iPhone and Mac apps share SwiftData models. CloudKit can mirror changes between signed installs. The assistant is optional. You can run the examples without a provider, credentials or a live account.

## What I learned testing it

I compared the day list with TickTick on my phone and Mac. That changed the way tasks group, how long a completed row stays visible and how much space the date gets. [My testing notes](docs/owner-testing.md) explain the trade-offs.

The hardest problem showed up when I completed work on the phone. The Mac could export successfully while the phone had a blocked queue. Read [the incident](docs/adr/003-sync.md) and [the paired-device test](runbooks/paired-sync.md).

The iOS distribution name was **Belay**. The code and Xcode scheme use **Rung**. The [TestFlight checklist](runbooks/testflight.md) shows how I distinguish a validated archive from a build actually installed on a phone. Run the offline example with Python 3.10 or newer.

    python3 -B tools/beta_check.py examples/beta.json

The fictional result is processed. No tester installation is recorded in that sample.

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

## Try a conflicting completion

On a Mac, run the following from the package root.

    swift test --jobs 4 --no-parallel --filter protectCompletionConflict

The fixture creates three rows. Two carry the same identifier and disagree about completion. The third looks like the open copy. After two repairs all three should remain, exactly one should retain its timestamp and the widget should refuse the ambiguous tap. [Why preserve duplicates?](docs/adr/004-repair.md)

Use the [recovery guide](runbooks/recovery.md) for an uncertain export and the [surface walkthrough](runbooks/surfaces.md) to compare the list, widget and share extension. Neither requires a live account for its package checks.

## Reproduce a blocked completion offline

    python3 -B tools/replay.py examples/traces/undo.json
    python3 -B tools/review.py
    python3 -B tools/target_check.py
    python3 -B -m unittest discover -s tools -v

Expect `verified` for the fictional undo. Follow the [trace guide](runbooks/replay.md) to break the receipt and inspect the failure. The [decision record](docs/adr/005-witness.md) explains why both fields matter. Run the configuration check on the untouched example before customizing identifiers. It reads source plists and cannot validate a signed archive.

For a Swift comparison run `swift test --jobs 4 --no-parallel --filter quietDevicePair`. The test moves values explicitly between two local stores. Neither exercise contacts iCloud.

[Browse individual decisions and recorded checks](docs/checks/README.md)

Try the [fictional upgrade](runbooks/testflight.md#check-an-upgrade) after the single-build example.
