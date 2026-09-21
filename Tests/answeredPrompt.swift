import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func answeredPrompt() throws {
    let row = TaskItem(title: "Slot")
    row.awaitsSchedule = true
    let request = UNNotificationRequest(identifier: row.uid + "~ask", content: UNMutableNotificationContent(), trigger: nil)
    func obsolete() -> Bool { NotificationScheduler.isFinished(request, delivered: .now, open: [row.uid: row]) }
    #expect(!obsolete())
    row.dueDate = Date(timeIntervalSince1970: 100)
    #expect(obsolete())
}
