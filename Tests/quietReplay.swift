import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func quietReplay() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    let row = TaskItem(title: "Lens")
    context.insert(row)
    row.timeZoneID = try #require(TimeZone(identifier: "UTC")).identifier
    row.modifiedAt = Date(timeIntervalSince1970: 120)
    let entry = ImportEntry(title: "Lens")
    let file = ImportFile(defaultTimeZone: "UTC", tasks: [entry])
    let preview = TaskImporter.apply(file, in: context, dryRun: true)
    let report = TaskImporter.apply(file, in: context, dryRun: false)
    #expect(preview.unchanged == 1 && report.unchanged == 1)
    #expect(row.modifiedAt == Date(timeIntervalSince1970: 120))
}
