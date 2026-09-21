import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func previewPresetName() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    let row = TaskItem(title: "Lens")
    context.insert(row)
    row.timeZoneID = try #require(TimeZone(identifier: "UTC")).identifier
    row.dueDate = try #require(TaskImporter.parseDue("2030-01-01 10:00", zone: TimeZone(identifier: "UTC")!)).date
    row.reminderMinutes = [30]
    context.insert(LadderPreset(name: "Short", minutes: [30]))
    let entry = ImportEntry(title: "Lens", due: "2030-01-01 10:00", ladder: "Short")
    let file = ImportFile(defaultTimeZone: "UTC", tasks: [entry])
    let preview = TaskImporter.apply(file, in: context, dryRun: true)
    let report = TaskImporter.apply(file, in: context, dryRun: false)
    #expect(preview.updated == 1 && report.updated == 1 && row.ladderID == "Short")
}
