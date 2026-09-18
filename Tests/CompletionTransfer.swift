import Foundation
import Testing
@testable import RungCore

import SwiftData

@Test @MainActor func independentReadersSeeBothFields() throws {
    let store = try ModelContainer(for: RungStore.schema,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let writer = ModelContext(store)
    let item = TaskItem(title: "Calibration", dueDate: Date.now.addingTimeInterval(7200))
    item.triggers = [.oneHour]
    writer.insert(item)
    try writer.save()
    for expected in [true, false] {
        let changed = WidgetAction.toggle(uid: item.uid, in: writer)
        #expect(changed)
        let reader = ModelContext(store)
        let rows = try reader.fetch(FetchDescriptor<TaskItem>())
        let saved = try #require(rows.first)
        #expect(saved.isCompleted == expected)
        #expect((saved.completedAt != nil) == expected)
        #expect(NotificationScheduler.window(from: rows).isEmpty == expected)
    }
}
