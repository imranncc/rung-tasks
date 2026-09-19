import Foundation
import Testing
@testable import RungCore

@Test @MainActor func catchUpAfterAbsence() throws {
    let t = TaskItem(title: "Request time")
    t.timeZoneID = "UTC"
    t.awaitsSchedule = true
    t.scheduleAskDays = 7
    t.scheduleAskedAt = Date(timeIntervalSince1970: 0)
    let morning = Date(timeIntervalSince1970: 28 * 86400 + 32400)
    #expect(t.nextScheduleAsk(now: morning.addingTimeInterval(-1)) == morning)
    #expect(t.nextScheduleAsk(now: morning) == morning.addingTimeInterval(7 * 86400))
}
