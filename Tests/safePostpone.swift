import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func safePostpone() throws {
    let a = TaskItem(title: "A"), b = TaskItem(title: "B")
    a.awaitsSchedule = true
    b.uid = a.uid
    #expect(NotificationScheduler.questionTarget(a.uid, in: [a,b]) == nil)
    #expect(NotificationScheduler.questionTarget(a.uid, in: [a]) === a)
    a.isCompleted = true
    #expect(NotificationScheduler.questionTarget(a.uid, in: [a]) == nil)
}
