import Foundation
import SwiftData

/// One store, shared by the app and the widget.
///
/// Without the App Group the widget gets its *own* SwiftData file and silently
/// shows an empty list forever - the single most common way a widget-backed app
/// ships broken. Both targets must build their container from here.
public enum RungStore {
    public static let appGroup   = "group.com.example.Rung"
    public static let iCloudName = "iCloud.com.example.Rung"

    /// Non-nil when the CloudKit-backed store could not be opened, so the app
    /// is running local-only. Surfaced in the UI rather than swallowed.
    public nonisolated(unsafe) static var cloudKitFailure: String?

    public static let schema = Schema([TaskItem.self, Board.self, Tag.self, LadderPreset.self, Conversation.self])

    /// The App Group container is preferred - it's what lets the widget read the
    /// same store - but `ModelConfiguration(groupContainer:)` TRAPS when the group
    /// doesn't exist rather than throwing, so a `try?` around the container never
    /// catches it. Check the group resolves first; fall back to a local store when
    /// it doesn't (simulator, or before entitlements are provisioned).
    public static func container(inMemory: Bool = false) throws -> ModelContainer {
        if isSharing {
            let shared = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: inMemory,
                groupContainer: .identifier(appGroup),
                cloudKitDatabase: .private(iCloudName))
            do {
                return try ModelContainer(for: schema, configurations: shared)
            } catch {
                // Reaching here means no iCloud sync at all. This used to be a
                // `try?`, so a schema that CloudKit rejected looked exactly like
                // a working app that just never synced. Record it instead.
                cloudKitFailure = String(describing: error)
                print("[Rung] CloudKit store unavailable, using local store: \(error)")
            }
        }

        let local = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: local)
    }

    /// True when the widget and app are actually sharing one store.
    public static var isSharing: Bool {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) != nil
    }

    /// Shared defaults: the one channel a widget extension and the app both
    /// have write access to without going through the store.
    public static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroup) ?? .standard
    }

    /// Set by the widget's plus button, cleared by the app once it has opened
    /// the add field. A widget cannot hand the app a payload, only launch it,
    /// so the intent leaves a note here and the app reads it on becoming active.
    public static let widgetWantsAddKey = "widget.wantsAdd"
}

extension RungStore {
    @MainActor static func takeWidgetAdd(from defaults: UserDefaults) -> Bool {
        guard defaults.bool(forKey: widgetWantsAddKey) else { return false }
        defaults.removeObject(forKey: widgetWantsAddKey)
        return true
    }
}
