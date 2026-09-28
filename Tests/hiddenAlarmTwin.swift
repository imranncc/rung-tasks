import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import RungCore

@Test @MainActor func hiddenAlarmTwin() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    let now = Date(timeIntervalSince1970: 1000)
    let target = TaskItem(title: "Target", dueDate: now + 600)
    let other = TaskItem(title: "Other")
    let safe = TaskItem(title: "Safe", dueDate: now + 900)
    target.uid = "same"
    other.uid = "same"
    safe.uid = "safe"
    for task in [target, other, safe] {
        task.triggers = [.onTime]
        context.insert(task)
    }
    try context.save()
    func ids() throws -> [String] {
        let rows = try NotificationScheduler.readEligible(in: context)
        return NotificationScheduler.window(from: rows, now: now).map { $0.identifier }
    }
    #expect(try ids() == ["safe~0"])
    other.isCompleted = true
    #expect(try ids() == ["safe~0"])
    other.uid = "archived"
    #expect(try ids() == ["same~0", "safe~0"])
}
