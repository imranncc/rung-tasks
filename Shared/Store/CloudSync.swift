import Foundation
import CoreData
import CloudKit
import SwiftData
import SQLite3

/// What iCloud is doing, and a way to make it do it now.
///
/// ## Why a button exists at all
///
/// A term of deadlines was imported on the Mac and never appeared on the phone.
/// Everything looked right from both ends: the rows were in the store, their
/// mirroring metadata said uploaded, and the phone was signed into the same
/// account. There was no screen anywhere that said otherwise, so the only way
/// to find out was to read the CloudKit tables out of the SQLite file by hand.
/// That is not a thing anyone should have to do to answer "where is my
/// assignment".
///
/// So: the app now says when it last talked to iCloud, how many records are
/// still waiting to go up, and offers to send them.
///
/// ## What "force a sync" can honestly mean
///
/// `NSPersistentCloudKitContainer` has no public "sync now". Mirroring watches
/// persistent history and exports what it finds, on its own schedule. What it
/// cannot ignore is a new transaction - so `pushEverything` writes to every
/// task, which puts them all back in the history the exporter is watching.
/// That is a real push, not a placebo, and it is why the button touches
/// `modifiedAt` rather than pretending to poke the engine.
///
/// The import direction has no equivalent: nothing local can make the server
/// hand over records sooner. The panel is honest about that and reports when
/// the last import landed instead of offering a button that would do nothing.
@MainActor
public final class CloudSync: ObservableObject {
    public static let shared = CloudSync()

    @Published public private(set) var lastImport: Date?
    @Published public private(set) var lastExport: Date?
    @Published public private(set) var trouble: String?
    @Published public private(set) var pushing = false
    @Published public private(set) var note: String?

    private var watcher: Task<Void, Never>?

    // Remembered across launches. The first version of this panel only knew
    // about events it had seen since the app opened, so a phone that had not
    // synced in a week and a phone that had never synced at all both said
    // "Never" - which is the one distinction the panel exists to make.
    private static let importKey = "cloud.lastImport"
    private static let exportKey = "cloud.lastExport"
    private static let troubleKey = "cloud.lastTrouble"

    private init() {
        let defaults = RungStore.defaults
        lastImport = defaults.object(forKey: Self.importKey) as? Date
        lastExport = defaults.object(forKey: Self.exportKey) as? Date
        trouble = defaults.string(forKey: Self.troubleKey)
    }

    /// True when this install is actually mirroring. A local-only store is not
    /// a sync problem to be diagnosed, it is a different situation entirely.
    public var mirroring: Bool { RungStore.isSharing && RungStore.cloudKitFailure == nil }

    public func watch(container: ModelContainer) {
        guard watcher == nil, RungStore.isSharing else { return }
        watcher = Task { @MainActor in
            let events = NotificationCenter.default.notifications(
                named: NSPersistentCloudKitContainer.eventChangedNotification)
            for await sent in events {
                let key = NSPersistentCloudKitContainer.eventNotificationUserInfoKey
                guard let event = sent.userInfo?[key]
                        as? NSPersistentCloudKitContainer.Event,
                      let ended = event.endDate else { continue }

                switch event.type {
                case .import:
                    lastImport = ended
                    RungStore.defaults.set(ended, forKey: Self.importKey)
                case .export:
                    lastExport = ended
                    RungStore.defaults.set(ended, forKey: Self.exportKey)
                default: break
                }

                if event.succeeded {
                    trouble = nil
                    RungStore.defaults.removeObject(forKey: Self.troubleKey)
                } else if let error = event.error {
                    trouble = Self.describe(error)
                    RungStore.defaults.set(trouble, forKey: Self.troubleKey)
                }

                // A deadline that arrived from the phone has no notification on
                // this device until something schedules one.
                if event.type == .import, event.succeeded {
                    await NotificationScheduler.shared.refresh(context: container.mainContext)
                }
            }
        }
    }

    /// What actually went wrong, rather than what CloudKit says first.
    ///
    /// A `partialFailure` is a wrapper: its own message is the useless "The
    /// operation couldn't be completed", and every real reason - a field the
    /// production schema has never been told about, a record another device
    /// changed first, an account with no room left - is inside
    /// `partialErrorsByItemID`. Showing only the wrapper is how a sync that has
    /// been broken for days reads as a mystery.
    nonisolated static func describe(_ error: Error) -> String {
        let outer = error as NSError
        guard let byItem = outer.userInfo[CKPartialErrorsByItemIDKey]
                as? [AnyHashable: Error], !byItem.isEmpty else {
            return "\(outer.localizedDescription) [\(outer.domain) \(outer.code)]"
        }

        // One line per distinct reason, with a count: fifty records failing for
        // one reason is one problem, not fifty.
        var counts: [String: Int] = [:]
        for (_, sub) in byItem {
            let inner = sub as NSError
            counts["\(inner.localizedDescription) [\(inner.code)]", default: 0] += 1
        }
        return counts.sorted { $0.value > $1.value }
            .map { "\($0.value) record(s): \($0.key)" }
            .joined(separator: "\n")
    }

    /// How many tasks the mirroring engine has not acknowledged yet.
    ///
    /// Read straight out of the store's own bookkeeping rather than guessed at.
    /// Zero here with a task still missing on another device means the record
    /// went up and the other device has not come down for it - which is a
    /// different problem, and worth being able to tell apart.
    public func pendingUploads(container: ModelContainer) -> Int {
        guard let url = container.configurations.first?.url else { return 0 }
        return Self.countPending(at: url)
    }

    nonisolated static func countPending(at url: URL) -> Int {
        // The mirroring tables are Core Data's own, not part of our schema, so
        // this reads them through sqlite rather than pretending they are
        // modelled. Read-only, and a failure to open just reports zero.
        var count = 0
        var db: OpaquePointer?
        guard sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else { return 0 }
        defer { sqlite3_close(db) }
        var stmt: OpaquePointer?
        let sql = "select count(*) from ANSCKRECORDMETADATA where ZNEEDSUPLOAD = 1"
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, sqlite3_step(stmt) == SQLITE_ROW {
            count = Int(sqlite3_column_int(stmt, 0))
        }
        sqlite3_finalize(stmt)
        return count
    }

    /// True when this device has no business being the source of truth.
    ///
    /// A device that has never received anything from iCloud has not seen what
    /// the others hold. Re-sending from it makes its copy the newest write for
    /// every task, which is exactly how a phone that is eight tasks behind
    /// quietly becomes the version everything else gets corrected to.
    public var neverReceived: Bool { lastImport == nil }

    /// Nudges the queue without touching a single task.
    ///
    /// This is the one to reach for when records are stuck: saving flushes
    /// pending changes and gives mirroring a fresh transaction to notice, and
    /// nothing a person wrote is modified, so it cannot lose an edit made
    /// somewhere else. It is also the one that surfaces the real error.
    @discardableResult
    public func retry(context: ModelContext) async -> String {
        guard !pushing else { return note ?? "" }
        pushing = true
        defer { pushing = false }

        guard mirroring else {
            note = "iCloud is off for this install, so there is nothing to sync."
            return note ?? ""
        }

        try? context.save()
        let before = (lastExport, lastImport)
        let deadline = Date.now.addingTimeInterval(30)
        while Date.now < deadline, (lastExport, lastImport) == before {
            try? await Task.sleep(for: .milliseconds(400))
        }

        if let failure = trouble {
            note = "iCloud is still refusing:\n\(failure)"
        } else if (lastExport, lastImport) == before {
            note = "No answer from iCloud in 30 seconds. It may still finish in the background."
        } else {
            note = "iCloud answered."
        }
        return note ?? ""
    }

    /// Puts every task back into the persistent history the exporter watches.
    ///
    /// The heavy option, and the one with a cost: re-stamping makes this
    /// device's copy of every task the newest write, so run it on the device
    /// whose copy is right. It only ever updates - nothing here deletes a
    /// record, so a task this device has never heard of is not at risk.
    @discardableResult
    public func pushEverything(context: ModelContext) async -> String {
        guard !pushing else { return note ?? "" }
        pushing = true
        defer { pushing = false }

        guard mirroring else {
            note = "iCloud is off for this install, so there is nothing to push."
            return note ?? ""
        }

        let tasks = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
        let stamp = Date.now
        for task in tasks { task.modifiedAt = stamp }
        do {
            try context.save()
        } catch {
            note = "Could not write: \(error.localizedDescription)"
            return note ?? ""
        }

        // Exporting is asynchronous; wait for the engine to say it finished
        // rather than claiming success the instant the save returns.
        let before = lastExport
        let deadline = Date.now.addingTimeInterval(30)
        while Date.now < deadline, lastExport == before {
            try? await Task.sleep(for: .milliseconds(400))
        }

        if let failure = trouble {
            note = "iCloud refused the upload:\n\(failure)"
        } else if lastExport == before {
            note = "Sent \(tasks.count) task(s). iCloud has not confirmed yet - "
                 + "it will finish in the background."
        } else {
            note = "Sent \(tasks.count) task(s) to iCloud."
        }
        return note ?? ""
    }

    public func clearNote() { note = nil }
}
