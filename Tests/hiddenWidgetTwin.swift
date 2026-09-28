import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import RungCore

@Test @MainActor func hiddenWidgetTwin() throws {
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
    func ids() -> [String] {
        WidgetData.snapshot(in: context, limit: 3, options: .init(), now: now).items.map(\.id)
    }
    #expect(ids() == ["safe"])
    #expect(!WidgetAction.toggle(uid: "same", in: context))
    other.uid = "separate"
    #expect(ids() == ["same", "safe"])
}
