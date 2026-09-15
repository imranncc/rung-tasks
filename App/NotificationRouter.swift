import Foundation
import SwiftUI
import SwiftData
import UserNotifications

/// What happens when the app asks "do you know the time yet?" and you answer.
///
/// A notification with buttons is only worth sending if pressing one does
/// something. Without a delegate the buttons render and then fall into nothing,
/// which is worse than not asking - so this exists to make the two answers real:
/// **Set time** opens the task on its date sheet, **Ask me again in a week**
/// pushes the question out and leaves the task alone.
@MainActor
final class NotificationRouter: NSObject, ObservableObject, UNUserNotificationCenterDelegate {

    static let shared = NotificationRouter()

    /// Set when a notification wants a task opened. RootView watches it, opens
    /// that task with the date sheet already up, and clears it.
    @Published var openTaskUID: String?

    /// Handed over once the container exists, so a button press can write.
    var container: ModelContainer?

    private override init() { super.init() }

    func start(container: ModelContainer) {
        self.container = container
        UNUserNotificationCenter.current().delegate = self
        NotificationScheduler.shared.registerCategories()
    }

    // MARK: Delegate

    /// A question that arrives while the app is open should still be visible -
    /// otherwise the one moment you are most able to answer it is the one moment
    /// it stays silent.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let info = response.notification.request.content.userInfo
        guard let uid = info["uid"] as? String else { return }
        let action = response.actionIdentifier

        await MainActor.run {
            switch action {
            case NotificationScheduler.laterAction:
                guard let context = self.container?.mainContext else { return }
                Task { await NotificationScheduler.shared.postpone(uid: uid, context: context) }
            default:
                // Both the Set time button and a plain tap mean the same thing:
                // show me the task so I can fill it in.
                self.openTaskUID = uid
            }
        }
    }
}
