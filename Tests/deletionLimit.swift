import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func deletionLimit() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    for index in 0..<6 {
        let t = TaskItem(title: "Same")
        t.uid = "row-\(index)"
        context.insert(t)
    }
    try context.save()
    let allowed = Reconcile.run(in: context)
    #expect(allowed.tasksMerged == 5)
    for _ in 0..<6 { context.insert(TaskItem(title: "Same")) }
    try context.save()
    let blocked = Reconcile.run(in: context)
    let count = try context.fetchCount(FetchDescriptor<TaskItem>())
    #expect(blocked.tasksMerged == 0 && count == 7)
}
