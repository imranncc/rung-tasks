import Foundation
import Testing
@testable import RungCore

import UserNotifications

@Test @MainActor func retainCurrentDelivery() {
    let due = Date(timeIntervalSince1970: 1_800_000_000)
    let task = TaskItem(title: "Open", dueDate: due)
    task.triggers = [.oneHour]
    let request = UNNotificationRequest(identifier: task.uid + "~60",
        content: UNMutableNotificationContent(), trigger: nil)
    for early in [60, 61] {
        let instant = due.addingTimeInterval(-3600 - Double(early))
        #expect(NotificationScheduler.isFinished(request, delivered: instant,
            open: [task.uid: task]) == (early == 61))
    }
}
