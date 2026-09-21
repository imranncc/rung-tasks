import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func importSaveReceipt() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    let file = ImportFile(tasks: [ImportEntry(title: "Lens")])
    let report = TaskImporter.apply(file, in: context, dryRun: false)
    #expect(report.created == 1 && !context.hasChanges)
    let reader = ModelContext(container)
    let rows = try reader.fetch(FetchDescriptor<TaskItem>())
    #expect(rows.first?.title == "Lens")
    let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    let text = try String(contentsOf: dir.appendingPathComponent("Shared/Import/TaskImport.swift"), encoding: .utf8)
    #expect(text.contains("Local save failed.") && !text.contains("try? context.save()"))
}
