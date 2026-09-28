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

    @Published private var progress = SyncProgress()
    public var lastImport: Date? { progress.received.success }
    public var lastExport: Date? { progress.sent.success }
    public var trouble: String? { progress.problem }
    @Published public private(set) var pushing = false
    @Published public private(set) var note: String?

    private var watcher: Task<Void, Never>?

    // Earlier timestamps included failed attempts. Start a new ledger.
    private static let ledgerKey = "cloud.success.v2"
    private init() {
        if let data = RungStore.defaults.data(forKey: Self.ledgerKey),
           let saved = try? JSONDecoder().decode(SyncProgress.self, from: data) {
            progress = saved
        }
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

                let failure = event.succeeded ? nil : (event.error.map(Self.describe) ?? "Transfer failed")
                switch event.type {
                case .import: progress.received.finish(at: ended, failure: failure)
                case .export: progress.sent.finish(at: ended, failure: failure)
                default: continue
                }
                if let data = try? JSONEncoder().encode(progress) {
                    RungStore.defaults.set(data, forKey: Self.ledgerKey)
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
        var counts: [String: Int] = [:]
        func collect(_ current: NSError, depth: Int) {
            if depth < 4, let nested = current.userInfo[CKPartialErrorsByItemIDKey]
                as? [AnyHashable: Error], !nested.isEmpty {
                for value in nested.values { collect(value as NSError, depth: depth + 1) }
            } else if depth < 4, let cause = current.userInfo[NSUnderlyingErrorKey] as? NSError {
                collect(cause, depth: depth + 1)
            } else {
                let kind = current.domain == CKErrorDomain ? "CloudKit" : "System"
                counts["\(kind) \(current.code)", default: 0] += 1
            }
        }
        collect(error as NSError, depth: 0)
        return counts.keys.sorted().map { "\($0) × \(counts[$0] ?? 0)" }.joined(separator: ", ")
    }

    /// How many tasks the mirroring engine has not acknowledged yet.
    ///
    /// Read straight out of the store's own bookkeeping rather than guessed at.
    /// Zero here with a task still missing on another device means the record
    /// went up and the other device has not come down for it - which is a
    /// different problem, and worth being able to tell apart.
    public func pendingUploads(container: ModelContainer) -> Int? {
        guard let url = container.configurations.first?.url else { return nil }
        return Self.countPending(at: url)
    }

    nonisolated static func countPending(at url: URL) -> Int? {
        // The mirroring tables are Core Data's own, not part of our schema, so
        // this reads them through sqlite rather than pretending they are
        // modelled. An unreadable store leaves the queue size unknown.
        var db: OpaquePointer?
        defer { if let db { sqlite3_close(db) } }
        guard sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else { return nil }
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        let sql = """
            SELECT count(CASE WHEN ZNEEDSUPLOAD = 1 THEN 1 END),
                   count(CASE WHEN ZNEEDSUPLOAD IS NULL OR ZNEEDSUPLOAD NOT IN (0,1) THEN 1 END)
            FROM ANSCKRECORDMETADATA
            """
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK,
              sqlite3_step(stmt) == SQLITE_ROW, sqlite3_column_int64(stmt, 1) == 0 else { return nil }
        return Int(sqlite3_column_int64(stmt, 0))
    }

    /// True when this device has no business being the source of truth.
    ///
    /// A device that has never received anything from iCloud has not seen what
    /// the others hold. Re-sending from it makes its copy the newest write for
    /// every task, which is exactly how a phone that is eight tasks behind
    /// quietly becomes the version everything else gets corrected to.
    public var canResend: Bool { mirroring && !pushing && progress.readyForResend }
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

        do { try context.save() }
        catch { note = "Local save failed. Check storage before retrying."; return note ?? "" }
        let before = progress
        let deadline = Date.now.addingTimeInterval(30)
        while Date.now < deadline, progress == before {
            do { try await Task.sleep(for: .milliseconds(400)) }
            catch { note = "Stopped waiting for iCloud."; return note ?? "" }
        }

        if let failure = trouble {
            note = "iCloud is still refusing:\n\(failure)"
        } else if progress == before {
            note = "No answer from iCloud in 30 seconds. It may still finish in the background."
        } else {
            note = "iCloud answered."
        }
        return note ?? ""
    }

    static func commitResend(_ tasks: [TaskItem], at stamp: Date, save: () throws -> Void) throws {
        let previous = tasks.map { $0.modifiedAt }
        for task in tasks { task.modifiedAt = stamp }
        do { try save() }
        catch {
            for (task, date) in zip(tasks, previous) { task.modifiedAt = date }
            throw error
        }
    }

    static func resendBlock(_ tasks: [TaskItem]) -> String? {
        guard !tasks.isEmpty else { return "No local tasks to resend." }
        var seen = Set<String>()
        for task in tasks {
            let uid = task.uid.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !uid.isEmpty, uid == task.uid, !uid.contains("~"), seen.insert(uid).inserted else {
                return "Resolve missing or conflicting task identifiers before resending."
            }
        }
        return nil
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

        guard progress.readyForResend else { return "Confirm a successful import and resolve sync errors first." }
        let tasks: [TaskItem]
        do { tasks = try context.fetch(FetchDescriptor<TaskItem>()) }
        catch { note = "Cannot read the local tasks."; return note ?? "" }
        if let reason = Self.resendBlock(tasks) {
            note = reason
            return reason
        }
        do {
            try Self.commitResend(tasks, at: .now) { try context.save() }
        } catch {
            note = "Could not write: \(error.localizedDescription)"
            return note ?? ""
        }

        // Exporting is asynchronous; wait for the engine to say it finished
        // rather than claiming success the instant the save returns.
        let before = progress.sent
        let deadline = Date.now.addingTimeInterval(30)
        while Date.now < deadline, progress.sent == before {
            do { try await Task.sleep(for: .milliseconds(400)) }
            catch { note = "Stopped waiting for iCloud."; return note ?? "" }
        }

        note = progress.sent.report(since: before)
        return note ?? ""
    }

    public func clearNote() { note = nil }
}
