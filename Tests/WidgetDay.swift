import Foundation
import Testing
@testable import RungCore

@Test @MainActor func todayIncludesOverdueAndLastInstant() {
    let now = Date.now
    let end = ListRules.cutoff(daysAhead: 0, now: now, calendar: .current)
    let rows = [TaskItem(title: "Next", dueDate: end), TaskItem(title: "No date"),
                TaskItem(title: "Late", dueDate: .distantPast),
                TaskItem(title: "Today", dueDate: end.addingTimeInterval(-0.25))]
    let entry = WidgetData.project(rows, limit: 5, options: .init(scope: .today), now: now)
    #expect(entry.items.map { $0.title } == ["Late", "Today"])
}
