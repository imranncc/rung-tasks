import Foundation
import Testing
@testable import RungCore

import SwiftData

@Test @MainActor func duplicateWidgetTarget() throws {
    let container = try ModelContainer(for: RungStore.schema,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let context = ModelContext(container)
    for title in ["North", "South"] {
        let row = TaskItem(title: title)
        row.uid = "conflict"
        context.insert(row)
    }
    try context.save()
    let changed = WidgetAction.toggle(uid: "conflict", in: context)
    #expect(!changed)
    let rows = try context.fetch(FetchDescriptor<TaskItem>())
    #expect(rows.count == 2 && rows.allSatisfy { !$0.isCompleted })
}
