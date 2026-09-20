import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func proposalMinutes() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    let row = TaskItem(title: "Lens")
    context.insert(row)
    row.triggers = [.oneHour]
    let n = ChangeApplier.apply([AssistChange(kind: .updateTask, match: "Lens", reminders: [15,-1])], in: context)
    #expect(n == 0 && row.reminderMinutes == [60])
}
