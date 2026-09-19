import Foundation
import SwiftData
import Testing
@testable import RungCore

@Test @MainActor func widgetRollsReminderWindow() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let store = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(store)
    let due = Date(timeIntervalSince1970: 1_800_000_000)
    let row = TaskItem(title: "Calibrate lens", dueDate: due)
    row.uid = "lens"
    row.repeatRule = .weekly
    row.triggers = [.oneHour]
    context.insert(row)
    try context.save()
    let changed = WidgetAction.toggle(uid: "lens", in: context)
    #expect(changed)
    let reader = ModelContext(store)
    let rows = try reader.fetch(FetchDescriptor<TaskItem>())
    let saved = try #require(rows.first)
    let next = try #require(Calendar.current.date(byAdding: .day, value: 7, to: due))
    #expect(rows.count == 1 && saved.uid == "lens")
    #expect(!saved.isCompleted && saved.completedAt == nil)
    #expect(saved.dueDate == next)
    let window = NotificationScheduler.window(from: rows, now: due - 7200, budget: 1)
    #expect(window.map(\.fireDate) == [next - 3600])
}

@Test func keepLocalHourThroughClockChanges() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/Toronto"))
    for (month, day, hours) in [(3,7,23), (10,31,25)] {
        let start = try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 9)))
        let end = try #require(RepeatRule.daily.next(after: start, calendar: calendar))
        #expect(calendar.component(.hour, from: end) == 9)
        #expect(end.timeIntervalSince(start) == Double(hours * 3600))
    }
}
