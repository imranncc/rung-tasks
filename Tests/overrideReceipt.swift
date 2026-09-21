import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func overrideReceipt() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    let entry = ImportEntry(title: "Lens",due: "2030-01-01 23:59",allDay: true)
    let file = ImportFile(defaultTimeZone: "UTC", tasks: [entry])
    let preview = TaskImporter.apply(file, in: context, dryRun: true)
    let report = TaskImporter.apply(file, in: context, dryRun: false)
    #expect(report.rows.first?.due == "2030-01-01")
    #expect(preview.rows.first?.due == report.rows.first?.due)
}
