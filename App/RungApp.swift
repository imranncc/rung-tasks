import SwiftUI
import SwiftData
import CoreData
import UserNotifications
#if os(iOS)
import BackgroundTasks
#endif

@main
struct RungApp: App {
    @Environment(\.scenePhase) private var scenePhase

    let container: ModelContainer = {
        do {
            let c = try RungStore.container()
            return c
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .task {
                    NotificationRouter.shared.start(container: container)
                    CloudSync.shared.watch(container: container)
                    await Bootstrap.prepare(container.mainContext)
                    await NotificationScheduler.shared.requestAuthorization()
                    await NotificationScheduler.shared.refresh(context: container.mainContext)
                }
        }
        .modelContainer(container)
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else {
                #if os(iOS)
                scheduleBackgroundRefresh()
                #endif
                return
            }
            Task { await NotificationScheduler.shared.refresh(context: container.mainContext) }
        }
        #if os(macOS)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Sync Reminders") {
                    Task { await NotificationScheduler.shared.refresh(context: container.mainContext) }
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
            }
        }
        #endif
    }

    #if os(iOS)
    /// Tops the rolling notification window back up without the app being opened.
    /// Register `com.rung.refresh` under BGTaskSchedulerPermittedIdentifiers in Info.plist.
    private func scheduleBackgroundRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: "com.rung.refresh")
        request.earliestBeginDate = Date(timeIntervalSinceNow: 6 * 60 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
    #endif
}

enum SeedData {
    /// Only what an empty app genuinely needs: the lists, and the five ladders
    /// so the reminder picker isn't blank. No tags and no sample tasks - those
    /// are yours to create.
    static func installIfNeeded(in context: ModelContext) {
        let boards = (try? context.fetch(FetchDescriptor<Board>())) ?? []
        if boards.isEmpty {
            context.insert(Board(name: "Inbox", symbol: "tray", colorHex: "#5B6976",
                                 sortIndex: 0, isInbox: true))
            context.insert(Board(name: "Personal", symbol: "house", colorHex: "#D9730D", sortIndex: 1))
            context.insert(Board(name: "School", symbol: "book", colorHex: "#2C6FD1", sortIndex: 2))
        }

        let ladders = (try? context.fetch(FetchDescriptor<LadderPreset>())) ?? []
        if ladders.isEmpty {
            for preset in LadderPreset.builtIns { context.insert(preset) }
        }

        try? context.save()
    }

}

/// What has to be true before the first screen means anything.
///
/// Seeding used to run the moment the container opened. On a fresh install that
/// is before CloudKit's first import has landed, so the store looks empty, the
/// lists and ladders get created a second time, and the account ends up with two
/// of everything - which is exactly what happened here. Waiting for that first
/// import closes the window; `Reconcile` cleans up any account that already
/// diverged, and catches the case where the wait times out on a slow network.
enum Bootstrap {

    /// Long enough for a normal first sync, short enough that a device with no
    /// iCloud at all is not left staring at an empty sidebar.
    static let firstImportGrace = Duration.seconds(8)

    @MainActor
    static func prepare(_ context: ModelContext) async {
        if RungStore.isSharing, RungStore.cloudKitFailure == nil {
            await waitForFirstImport(within: firstImportGrace)
        }

        SeedData.installIfNeeded(in: context)

        let repaired = Reconcile.run(in: context)
        if !repaired.isEmpty { print("[reconcile] \(repaired.summary)") }

    }

    /// Returns as soon as CloudKit finishes an import, or when the grace period
    /// runs out - whichever comes first. Never throws and never hangs.
    private static func waitForFirstImport(within grace: Duration) async {
        let watcher = Task { @MainActor in
            let events = NotificationCenter.default.notifications(
                named: NSPersistentCloudKitContainer.eventChangedNotification)
            for await note in events {
                let key = NSPersistentCloudKitContainer.eventNotificationUserInfoKey
                guard let event = note.userInfo?[key]
                        as? NSPersistentCloudKitContainer.Event else { continue }
                if SyncProgress.acceptsImport(isImport: event.type == .import,
                                              ended: event.endDate, success: event.succeeded) { return }
            }
        }
        let timer = Task {
            try? await Task.sleep(for: grace)
            watcher.cancel()
        }
        _ = await watcher.result
        timer.cancel()
    }
}
