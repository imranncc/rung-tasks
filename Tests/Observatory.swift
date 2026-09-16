import Foundation
import Testing
@testable import RungCore

import SwiftData

@Test @MainActor func observatoryReplay() throws {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    let bytes = try Data(contentsOf: root.appendingPathComponent("examples/observatory.json"))
    let file = try JSONDecoder().decode(ImportFile.self, from: bytes)
    let store = try ModelContainer(for: RungStore.schema,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let context = ModelContext(store)
    let initial = TaskImporter.apply(file, in: context, dryRun: false)
    let replay = TaskImporter.apply(file, in: context, dryRun: false)
    #expect(initial.created == 2)
    #expect(replay.created == 0)
    let rows = try context.fetch(FetchDescriptor<TaskItem>())
    #expect(rows.count == 2)
    let clock = ISO8601DateFormatter()
    let now = try #require(clock.date(from: "2030-01-01T10:00:00Z"))
    func show() -> [String] {
        let window = NotificationScheduler.window(from: rows, now: now, budget: 2)
        return window.map { String(clock.string(from: $0.fireDate).dropFirst(11).prefix(5)) + " " + $0.title }
    }
    let before = show()
    let dome = try #require(rows.first { $0.title == "Open dome" })
    dome.completeOrRecur()
    let after = show()
    print("UTC before", before, "after", after)
    #expect(before == ["11:00 Open dome", "11:45 Open dome"])
    #expect(after == ["12:00 Align lens", "12:30 Align lens"])
}
