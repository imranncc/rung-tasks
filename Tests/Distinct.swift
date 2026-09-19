import Foundation
import SwiftData
import Testing
@testable import RungCore

@Test @MainActor func preserveSeparateDeadlines() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let store = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(store)
    let epoch = Date(timeIntervalSince1970: 1_800_000_000)
    for offset in [0.125, 0.75] {
        context.insert(TaskItem(title: "Flash", dueDate: epoch.addingTimeInterval(offset)))
    }
    let a = Board(name: "Deck")
    let b = Board(name: "7|Deck")
    context.insert(a)
    context.insert(b)
    context.insert(TaskItem(title: "Track|none", dueDate: Date(timeIntervalSince1970: 7), board: a))
    context.insert(TaskItem(title: "Track", board: b))
    try context.save()
    let repair = Reconcile.run(in: context)
    #expect(repair.tasksMerged == 0)
    let rows = try ModelContext(store).fetch(FetchDescriptor<TaskItem>())
    #expect(rows.filter { $0.title == "Flash" }.count == 2)
    #expect(Set(rows.compactMap { $0.board?.name }) == ["Deck", "7|Deck"])
}
