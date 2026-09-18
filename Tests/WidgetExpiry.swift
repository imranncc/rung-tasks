import Foundation
import Testing
@testable import RungCore

@Test @MainActor func clearEachTick() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let a = TaskItem(title: "One", dueDate: now)
    let b = TaskItem(title: "Two", dueDate: now)
    a.isCompleted = true
    b.isCompleted = true
    a.completedAt = now
    b.completedAt = now.addingTimeInterval(1)
    func load(_ date: Date) -> Entry {
        WidgetData.project([a,b], limit: 3, options: .init(scope: .upcoming, showCompleted: true), now: date)
    }
    let start = load(now.addingTimeInterval(2))
    let timeline = WidgetData.timeline(starting: start) { load($0) }
    #expect(timeline.map { $0.items.count } == [2,1,0])
    #expect(timeline.map { $0.date.timeIntervalSince(now) } == [2,4,5])
    #expect(WidgetData.timeline(starting: start) { _ in start }.count == 1)
}
