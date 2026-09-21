import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func removedRung() throws {
    let row = TaskItem(title: "Lens", dueDate: Date(timeIntervalSince1970: 7200))
    row.reminderMinutes = [60,30]
    let request = UNNotificationRequest(identifier: row.uid + "~30", content: UNMutableNotificationContent(), trigger: nil)
    func obsolete() -> Bool { NotificationScheduler.isFinished(request, delivered: Date(timeIntervalSince1970: 5400), open: [row.uid: row]) }
    #expect(!obsolete())
    row.reminderMinutes = [60]
    #expect(obsolete())
    row.reminderMinutes = [30]
    row.dueDate = nil
    #expect(obsolete())
}
