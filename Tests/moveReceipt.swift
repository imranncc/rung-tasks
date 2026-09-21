import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func moveReceipt() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    let row = TaskItem(title: "Lens")
    context.insert(row)
    let a = Board(name: "One"), b = Board(name: "Two")
    context.insert(a)
    context.insert(b)
    row.board = a
    let entry = ImportEntry(title: "Lens", board: "Two")
    let file = ImportFile(defaultTimeZone: "UTC", tasks: [entry])
    let preview = TaskImporter.apply(file, in: context, dryRun: true)
    let report = TaskImporter.apply(file, in: context, dryRun: false)
    #expect(preview.rows.first?.detail == report.rows.first?.detail)
    #expect(report.rows.first?.detail == "moving to Two from One")
}
