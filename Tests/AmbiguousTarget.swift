import Foundation
import Testing
@testable import RungCore

import SwiftData

@Test @MainActor func requireOneTarget() throws {
    let store = try ModelContainer(for: RungStore.schema,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let context = ModelContext(store)
    for title in ["Review", "Review", "Debrief"] { context.insert(TaskItem(title: title)) }
    try context.save()
    let count = ChangeApplier.apply([
        AssistChange(kind: .deleteTask, match: "Review"),
        AssistChange(kind: .updateTask, match: "REVIEW", title: "Wrong"),
        AssistChange(kind: .updateTask, match: "Debrief", title: "Done")
    ], in: context)
    #expect(count == 1)
    let rows = try context.fetch(FetchDescriptor<TaskItem>())
    #expect(rows.map { $0.title }.sorted() == ["Done", "Review", "Review"])
}
