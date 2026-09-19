import Foundation
import SwiftData
import Testing
@testable import RungCore

@Test @MainActor func protectCompletionConflict() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let store = try ModelContainer(for: RungStore.schema, configurations: config)
    let writer = ModelContext(store)
    let stamp = Date(timeIntervalSince1970: 1_800_000_000)
    for suffix in ["open", "done", "other"] {
        let row = TaskItem(title: "Check lens", dueDate: stamp)
        row.uid = suffix == "other" ? "independent" : "collision"
        row.isCompleted = suffix == "done"
        row.completedAt = row.isCompleted ? stamp : nil
        writer.insert(row)
    }
    try writer.save()
    for _ in 0..<2 {
        let repair = Reconcile.run(in: writer)
        #expect(repair.tasksMerged == 0)
        let changed = WidgetAction.toggle(uid: "collision", in: writer)
        #expect(!changed)
    }
    let rows = try ModelContext(store).fetch(FetchDescriptor<TaskItem>())
    #expect(rows.count == 3)
    #expect(rows.filter { $0.isCompleted && $0.completedAt == stamp }.count == 1)
    #expect(rows.filter { !$0.isCompleted && $0.completedAt == nil }.count == 2)
}
