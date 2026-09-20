import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func unknownRowZone() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    let row = TaskItem(title: "Lens")
    context.insert(row)
    let entry = ImportEntry(title: "Lens", due: "2030-01-10 09:00", timeZone: "Orbit/West")
    let file = ImportFile(defaultTimeZone: "UTC", tasks: [entry])
    let preview = TaskImporter.apply(file, in: context, dryRun: true)
    let report = TaskImporter.apply(file, in: context, dryRun: false)
    #expect(preview.rejected == 1 && report.rejected == 1 && row.dueDate == nil)
}
