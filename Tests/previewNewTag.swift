import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func previewNewTag() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    let row = TaskItem(title: "Lens")
    context.insert(row)
    row.timeZoneID = try #require(TimeZone(identifier: "UTC")).identifier
    let entry = ImportEntry(title: "Lens", course: "Optics")
    let file = ImportFile(defaultTimeZone: "UTC", tasks: [entry])
    let preview = TaskImporter.apply(file, in: context, dryRun: true)
    let report = TaskImporter.apply(file, in: context, dryRun: false)
    #expect(preview.updated == 1 && report.updated == 1)
    #expect(row.tags?.count == 1)
}
