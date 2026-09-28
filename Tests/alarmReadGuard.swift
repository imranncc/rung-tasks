import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func alarmReadGuard() throws {
    let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    let source = try String(contentsOf: dir.appendingPathComponent("Shared/Notifications/NotificationScheduler.swift"), encoding: .utf8)
    let read = try #require(source.range(of: "guard let open = try? fetchOpenTasks(context: context) else { return }"))
    let remove = try #require(source.range(of: "center.removePendingNotificationRequests"))
    #expect(read.upperBound < remove.lowerBound)
    #expect(source.contains("let tasks = try context.fetch(descriptor)"))
}
