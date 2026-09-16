import Foundation
import Testing
@testable import RungCore

@Test func intervalsMustAdvance() {
    for raw in ["every:0:week", "every:-3:day", "every::2:month"] {
        #expect(RepeatRule.parse(raw) == nil)
        #expect(RepeatRule(raw: raw) == .never)
    }
    #expect(RepeatRule.parse("every:3:week") == .every(3, .week))
}
