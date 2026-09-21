import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func noImplicitMove() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    let row = TaskItem(title: "Lens")
    context.insert(row)
    context.insert(Board(name: "Inbox", isInbox: true))
    let n = ChangeApplier.apply([AssistChange(kind: .updateTask, match: "Lens", notes: "Dust")], in: context)
    #expect(n == 1 && row.board == nil && row.notes == "Dust")
}
