import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func clearRolledMarker() throws {
    let t = TaskItem(title: "Lens", dueDate: Date(timeIntervalSince1970: 100))
    t.repeatRule = .weekly
    t.completedAt = Date(timeIntervalSince1970: 80)
    let advanced = t.completeOrRecur()
    #expect(advanced && !t.isCompleted && t.completedAt == nil)
}
