import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func retireQuestionAnchor() throws {
    let t = TaskItem(title: "Slot")
    t.awaitsSchedule = true
    t.scheduleAskedAt = Date(timeIntervalSince1970: 1)
    var d = DueDraft.from(t)
    d.date = Date(timeIntervalSince1970: 1800000000)
    d.apply(to: t)
    #expect(!t.awaitsSchedule && t.scheduleAskedAt == nil)
}
