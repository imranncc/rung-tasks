import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import RungCore

@Test @MainActor func reopenOccurrence() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: folder) }
    func open() throws -> ModelContext {
        let cfg = ModelConfiguration(schema: RungStore.schema, url: folder.appendingPathComponent("sky.store"), cloudKitDatabase: .none)
        return ModelContext(try ModelContainer(for: RungStore.schema, configurations: cfg))
    }
    let before = try #require(ISO8601DateFormatter().date(from: "2026-10-31T13:00:00Z"))
    try autoreleasepool {
        let writer = try open()
        let row = TaskItem(title: "Align lens", dueDate: before)
        row.uid = "lens"
        row.timeZoneID = "America/Toronto"
        row.repeatRule = .daily
        row.triggers = [.oneHour]
        writer.insert(row)
        try writer.save()
        let changed = WidgetAction.toggle(uid: "lens", in: writer)
        #expect(changed)
    }
    let reader = try open()
    let rows = try NotificationScheduler.readEligible(in: reader)
    let saved = try #require(rows.first)
    #expect(saved.timeZoneID == "America/Toronto" && saved.repeatRule == .daily)
    #expect(saved.dueDate == before + 90000 && saved.completedAt == nil)
    let requests = NotificationScheduler.window(from: rows, now: before)
    #expect(requests.map(\.identifier) == ["lens~60"])
    #expect(requests.first?.fireDate == before + 86400)
}
