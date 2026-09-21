import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func requestRouting() throws {
    let now = Date(timeIntervalSince1970: 1800000000)
    let t = TaskItem(title: "Lens", dueDate: now + 864000)
    t.isAllDay = true
    t.awaitsSchedule = true
    t.uid = "lens"
    t.triggers = [.oneHour]
    let window = NotificationScheduler.window(from: [t], now: now)
    let ask = try #require(window.first { $0.kind == .question }).makeRequest()
    let alert = try #require(window.first { $0.kind == .reminder }).makeRequest()
    #expect(ask.content.sound == nil && ask.content.interruptionLevel == .active)
    #expect(ask.content.categoryIdentifier == NotificationScheduler.questionCategory)
    #expect(alert.content.sound != nil && alert.content.interruptionLevel == .timeSensitive)
    #expect(ask.content.threadIdentifier == "lens" && alert.content.threadIdentifier == "lens")
    #expect(ask.identifier != alert.identifier)
}
