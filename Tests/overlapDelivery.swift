import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import RungCore

@Test @MainActor func overlapDelivery() throws {
    let due = Date(timeIntervalSince1970: 1800000000)
    let row = TaskItem(title: "Dome", dueDate: due)
    row.timeZoneID = "UTC"
    row.repeatRule = .daily
    row.reminderMinutes = [2880, 60]
    #expect(row.completeOrRecur())
    let next = try #require(row.dueDate)
    func stale(_ minutes: Int, _ at: Date) -> Bool {
        let r = UNNotificationRequest(identifier: row.uid + "~\(minutes)", content: UNMutableNotificationContent(), trigger: nil)
        return NotificationScheduler.isFinished(r, delivered: at, open: [row.uid: row])
    }
    #expect(stale(60, due - 3600))
    #expect(!stale(2880, next - 172800))
    #expect(!stale(60, next - 3660))
    #expect(stale(60, next - 3661))
}
