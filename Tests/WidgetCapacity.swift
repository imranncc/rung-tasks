import Foundation
import Testing
@testable import RungCore

@Test @MainActor func preserveOpenCapacity() {
    let t = Date.now
    let done = TaskItem(title: "Done", dueDate: t)
    done.isCompleted = true
    done.completedAt = t
    let a = TaskItem(title: "Open", dueDate: t.addingTimeInterval(5))
    let b = TaskItem(title: "Later", dueDate: t.addingTimeInterval(10))
    let opts = WidgetOptions(scope: .upcoming, showCompleted: true)
    for count in [-1, 0, 1] {
        let e = WidgetData.project([done, b, a], limit: count, options: opts, now: t)
        #expect(e.items.count == max(count, 0))
        #expect(e.items.first?.title == (count == 1 ? "Open" : nil))
        #expect(e.total == 2)
        #expect(e.clearsAt == nil)
    }
}
