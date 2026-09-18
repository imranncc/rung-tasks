import Foundation
import Testing
@testable import RungCore

import SwiftData

@Test @MainActor func completionSurvivesReopen() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: folder) }
    func open() throws -> ModelContainer {
        let config = ModelConfiguration(schema: RungStore.schema, url: folder.appendingPathComponent("sample.store"),
                                        cloudKitDatabase: .none)
        return try ModelContainer(for: RungStore.schema, configurations: config)
    }
    let stamp = Date(timeIntervalSince1970: 1_800_000_000)
    try autoreleasepool {
        let store = try open()
        let context = ModelContext(store)
        let row = TaskItem(title: "Dome")
        row.isCompleted = true
        row.completedAt = stamp
        context.insert(row)
        try context.save()
    }
    let store = try open()
    let context = ModelContext(store)
    let rows = try context.fetch(FetchDescriptor<TaskItem>())
    #expect(rows.count == 1)
    #expect(rows.first?.isCompleted == true)
    #expect(rows.first?.completedAt == stamp)
}
