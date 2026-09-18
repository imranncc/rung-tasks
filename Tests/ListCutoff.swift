import Foundation
import Testing
@testable import RungCore

@Test func includeEntireSeventhDay() throws {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = try #require(TimeZone(secondsFromGMT: 0))
    let start = Date(timeIntervalSince1970: 12345)
    let end = ListRules.cutoff(daysAhead: 7, now: start, calendar: c)
    #expect(end.timeIntervalSince1970 == 8 * 86400)
    #expect(Date(timeIntervalSince1970: 8 * 86400 - 0.5) < end)
    #expect(ListRules.cutoff(daysAhead: 0, now: start, calendar: c).timeIntervalSince1970 == 86400)
}
