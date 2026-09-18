import Foundation
import Testing
@testable import RungCore

@Test func widgetUsesCalendarMidnight() throws {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = try #require(TimeZone(identifier: "America/Toronto"))
    for (month, day, hours) in [(3, 8, 23), (11, 1, 25)] {
        let start = try #require(c.date(from: DateComponents(year: 2026, month: month, day: day)))
        let end = ListRules.cutoff(daysAhead: 0, now: start, calendar: c)
        #expect(end.timeIntervalSince(start) == Double(hours * 3600))
    }
}
