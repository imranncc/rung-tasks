import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func invalidRepeatTag() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    let entry = ImportEntry(title: "Lens", course: "Optics", repeatRule: "sometimes")
    let file = ImportFile(defaultTimeZone: "UTC", tasks: [entry])
    let preview = TaskImporter.apply(file, in: context, dryRun: true)
    let report = TaskImporter.apply(file, in: context, dryRun: false)
    let tags = try context.fetch(FetchDescriptor<RungCore.Tag>())
    #expect(tags.isEmpty && preview.rejected == 1 && report.rejected == 1)
}
