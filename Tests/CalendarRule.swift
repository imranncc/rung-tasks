import Foundation
import Testing
@testable import RungCore

@Test func skipWeekend() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
    calendar.locale = Locale(identifier: "en_US")
    let friday = try #require(calendar.date(from: DateComponents(year: 2024, month: 1, day: 5)))
    let next = try #require(RepeatRule.weekdays.next(after: friday, calendar: calendar))
    #expect(calendar.component(.day, from: next) == 8)
    #expect(RepeatRule.never.next(after: friday, calendar: calendar) == nil)
}
