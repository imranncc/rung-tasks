import Foundation
import Testing
@testable import RungCore

@Test @MainActor func onlyRecurringItemsRemainOpen() throws {
    let due = Date(timeIntervalSince1970: 1_800_000_000)
    let t = TaskItem(title: "North dome", dueDate: due)
    t.apply(LadderPreset(name: "Short", minutes: [0, 15]))
    t.repeatRule = .weekly
    let advanced = t.completeOrRecur()
    #expect(advanced)
    #expect(try #require(t.dueDate) > due)
    #expect(t.pendingFireDates(after: due).count == 2)
    t.repeatRule = .never
    let finished = t.completeOrRecur()
    #expect(!finished)
    #expect(t.pendingFireDates(after: due).isEmpty)
}
