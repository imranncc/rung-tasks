import Foundation
import Testing
@testable import RungCore

@Test func springGapIsNotADeadline() throws {
    let zone = try #require(TimeZone(identifier: "America/Toronto"))
    #expect(TaskImporter.parseDue("2026-03-08 02:30", zone: zone) == nil)
    for time in ["01:30", "03:30"] {
        #expect(TaskImporter.parseDue("2026-03-08 " + time, zone: zone) != nil)
    }
}
