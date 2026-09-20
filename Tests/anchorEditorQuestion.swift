import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func anchorEditorQuestion() throws {
    let t = TaskItem(title: "Choose time")
    var d = DueDraft.from(t)
    d.awaitsSchedule = true
    d.scheduleAskDays = 0
    d.apply(to: t)
    let anchor = try #require(t.scheduleAskedAt)
    #expect(t.scheduleAskDays == 1)
    d.apply(to: t)
    #expect(t.scheduleAskedAt == anchor)
}
