import Foundation
import Testing
@testable import RungCore

@Test @MainActor func questionMustPrecedeDeadline() {
    let noon = Date(timeIntervalSince1970: 43200)
    let t = TaskItem(title: "Call", dueDate: noon.addingTimeInterval(3600))
    t.timeZoneID = "UTC"
    t.isAllDay = true
    t.awaitsSchedule = true
    #expect(t.nextScheduleAsk(now: noon) == nil)
    t.dueDate = noon.addingTimeInterval(86400)
    #expect(t.nextScheduleAsk(now: noon) == noon.addingTimeInterval(21 * 3600))
}
