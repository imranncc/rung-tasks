import Foundation
import Testing
@testable import RungCore

@Test func rejectLossyOffsets() {
    for bad in ["-P", "-PT", "-PT3", "-PT1H2H", "-PT30S", "PT5M", "-PT999999999999999999999H"] {
        #expect(Trigger(rfc5545: bad) == nil)
    }
    #expect(Trigger(rfc5545: "-PT120S")?.minutesBefore == 2)
    #expect(Trigger(rfc5545: "-P1DT1H5M")?.minutesBefore == 1505)
}
