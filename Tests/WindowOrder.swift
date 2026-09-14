import Foundation
import Testing
@testable import RungCore

@Test @MainActor func stableBoundary() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    func make(_ id: String) -> TaskItem {
        let t = TaskItem(title: id, dueDate: now.addingTimeInterval(3600))
        t.uid = id
        t.triggers = [.onTime]
        return t
    }
    let a = make("a"), b = make("b")
    for tasks in [[b, a, a], [a, a, b]] {
        let rows = NotificationScheduler.window(from: tasks, now: now, budget: 2)
        #expect(rows.map { $0.title } == ["a", "b"])
        #expect(NotificationScheduler.window(from: tasks, now: now, budget: 1).first?.title == "a")
        for budget in [0, -1] {
            #expect(NotificationScheduler.window(from: tasks, now: now, budget: budget).isEmpty)
        }
    }
}
