import Foundation
import Testing
@testable import RungCore

@Test func dateTokensMustBeComplete() throws {
    let zone = try #require(TimeZone(secondsFromGMT: 0))
    for raw in ["", "   ", "2028-X-02-29", "2028-02-29 09:x:30", "2028-02-29 09::30"] {
        #expect(TaskImporter.parseDue(raw, zone: zone) == nil)
    }
    #expect(TaskImporter.parseDue("2028-02-29 09:30", zone: zone) != nil)
}
