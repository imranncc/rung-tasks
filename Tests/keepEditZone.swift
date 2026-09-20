import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func keepEditZone() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    let row = TaskItem(title: "Lens")
    context.insert(row)
    row.timeZoneID = "Asia/Tokyo"
    let n = ChangeApplier.apply([AssistChange(kind: .updateTask, match: "Lens", notes: "Clean")],
                                in: context, zone: try #require(TimeZone(secondsFromGMT: 0)))
    #expect(n == 1 && row.timeZoneID == "Asia/Tokyo" && row.notes == "Clean")
}
