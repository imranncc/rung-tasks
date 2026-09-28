# TestFlight release review

Rung is the project name. The distribution name is Belay. Compare the build visible on the device before acting on a screenshot. An old add bar is a reason to check the installed version first.

## Check a fictional record

Run these from the project root with Python 3.10 or later.

    python3 -B tools/beta_check.py examples/beta.json
    python3 -B -m unittest discover -s tools -v

The example stops at processed. It makes no connection to Apple. The checker accepts a numeric build shared by the app, widget and share extension. The five Boolean fields represent evidence already collected for a single build. False means the evidence has yet to be recorded. Keep separate records for different testers.

## Review gates

| Gate | Evidence to retain privately | Stop when |
|---|---|---|
| Archive | Version, app and extension build numbers, scheme, intended environment | Identifier or extension build differs |
| Validation | Result for that archive | Signing, icon, privacy or entitlement checks fail |
| Upload | Explicit successful transfer for the same build | Only validation or a command invocation is visible |
| Processing | Build visible and processed in the correct app | Processing is pending or rejected |
| Assignment | Intended testing group can access it | Only an upload receipt exists |
| Installation | Version and build read from the test device | A screenshot lacks the installed build |
| Acceptance | Observed phone and Mac results for the same task | A local save is the only evidence |

Store no credential, account ID, signing file, console export or private tester details here. This project uses example identifiers, excludes icons and is unsuitable for direct distribution. A Git tag and a TestFlight build have separate identifiers. If a beta fails, pause rollout and verify the prior build against a disposable copy of the store before any downgrade.

## Check an upgrade

Run `python3 -B tools/upgrade_check.py examples/upgrade.json`. Use the [fictional upgrade](../examples/upgrade.json) only. The candidate must advance within the same numeric build series. The app, share extension and widget observations must all match the intended install. Change only the observed widget to 41. Expect `stop-build-mismatch` and a nonzero exit. If a target cannot be inspected, stop and record the gap privately. Do not infer installation from assignment.

Before a disposable upgrade, establish the two-row baseline. Lens is done with synthetic timestamp 100. Dome is open with one 60-minute reminder. Preserve the test installation and its data during the upgrade. After launch, check the intended shared store, both unique identities, completion fields and the full pending set. The checker expects these fixed synthetic values and prints `fixture-preserved`. This exercises the comparison only. Keep observations from real devices separate. Stop on fallback, loss or duplicates. Preserve both copies and avoid resets or bulk resend.
