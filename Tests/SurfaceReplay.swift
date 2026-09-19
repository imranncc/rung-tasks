import Foundation
import Testing
@testable import RungCore

@Test @MainActor func compareListAndWidget() throws {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let end = ListRules.cutoff(daysAhead: 0, now: now, calendar: .current)
    let early = TaskItem(title: "Dust shield", dueDate: now - 60)
    let last = TaskItem(title: "Mirror", dueDate: end - 1)
    let tomorrow = TaskItem(title: "Battery", dueDate: end)
    let rows = [last, tomorrow, early, TaskItem(title: "Draft")]
    var grace = CompletionGrace()
    grace.begin(early.uid)
    let ticket = try #require(grace.token(early.uid))
    early.isCompleted = true
    early.completedAt = now
    func widget(_ elapsed: Double, _ show: Bool) -> [String] {
        WidgetData.project(rows, limit: 3, options: .init(scope: .today, showCompleted: show),
                           now: now + elapsed).items.map(\.title)
    }
    #expect(widget(0, false) == ["Mirror"])
    #expect(widget(0, true) == ["Mirror", "Dust shield"])
    grace.expire(early.uid, ticket: ticket)
    #expect(grace.token(early.uid) == nil)
    #expect(widget(3.99, true) == ["Mirror", "Dust shield"])
    #expect(widget(4, true) == ["Mirror"])
    early.isCompleted = false
    early.completedAt = nil
    #expect(widget(5, false) == ["Dust shield", "Mirror"])
}
