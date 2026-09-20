import Foundation
import Testing
@testable import RungCore

import SwiftData

@Test @MainActor func rejectPartialEdits() throws {
    let store = try ModelContainer(for: RungStore.schema,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let context = ModelContext(store)
    context.insert(TaskItem(title: "Orbit"))
    try context.save()
    let n = ChangeApplier.apply([
        AssistChange(kind: .createTask, title: "Broken", due: "unknown"),
        AssistChange(kind: .updateTask, match: "Orbit", title: "Moved", due: "unknown"),
        AssistChange(kind: .createTask, title: "Undated")
    ], in: context)
    #expect(n == 1)
    let rows = try context.fetch(FetchDescriptor<TaskItem>())
    #expect(rows.map { $0.title }.sorted() == ["Orbit", "Undated"])
}
