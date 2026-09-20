import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func noPrefixDelete() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    let row = TaskItem(title: "Lens")
    context.insert(row)
    let short = ChangeApplier.apply([AssistChange(kind: .deleteTask, match: "Le")], in: context)
    #expect(short == 0)
    let exact = ChangeApplier.apply([AssistChange(kind: .deleteTask, match: "lens")], in: context)
    #expect(exact == 1)
}
