import Foundation
import Testing
@testable import RungCore

@Test @MainActor func stableAfterRefetch() {
    let a = TaskItem(title: "Check", dueDate: .distantFuture)
    let b = TaskItem(title: "Check", dueDate: a.dueDate)
    let c = TaskItem(title: "Archive")
    a.uid = "a"; b.uid = "b"; c.uid = "c"
    for input in [[b, a, c], [c, a, b]] {
        #expect(ListRules.ordered(input).map { $0.uid } == ["a", "b", "c"])
    }
}
