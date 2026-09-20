import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func proposalRepeat() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    let row = TaskItem(title: "Lens")
    context.insert(row)
    row.repeatRule = .weekly
    let bad = ChangeApplier.apply([AssistChange(kind: .updateTask, match: "Lens", title: "Lost", repeatRule: "every:0:week")], in: context)
    #expect(bad == 0 && row.repeatRule == .weekly && row.title == "Lens")
    let ok = ChangeApplier.apply([AssistChange(kind: .updateTask, match: "Lens", repeatRule: "every 3 weeks")], in: context)
    #expect(ok == 1 && row.repeatRule == .every(3, .week))
}
