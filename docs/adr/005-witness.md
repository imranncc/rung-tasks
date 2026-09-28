# Require a receiving observation

A zero queue can follow a successful write, an absent probe or an idle observer. Using that number as a receipt loses the distinction. A send callback identifies a direction and time but does not identify which task the peer read.

For the offline exercise, give each task a revision. Require an export by one writer and a read of that revision on the other side. Compare both completion values. If a newer edit is pending, discard the old witness. Require an explicit undo to clear the date.

The alternative is to select the largest revision whenever two writers edit offline. Revisions are local counters. Two writers can independently choose the same next number. Stop on divergence and preserve both copies. This sacrifices automatic resolution and makes missing observations visible.

This is a diagnostic model. It does not intercept the app, implement CloudKit merge policy or persist a server. Restart round-trips local revision tables within one Python process. The simulated peer reads the modeled payload. Real validation needs an independent fetch and a visible row on the second device.
