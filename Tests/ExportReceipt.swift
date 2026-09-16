import Foundation
import Testing
@testable import RungCore

@Test func exportIsNotDelivery() {
    let prior = SyncProgress.Lane()
    var sent = prior
    #expect(sent.report(since: prior).hasPrefix("Waiting"))
    sent.finish(at: .distantPast, failure: "quota")
    #expect(sent.report(since: prior).contains("failed"))
    sent.finish(at: .now, failure: nil)
    #expect(sent.report(since: prior).contains("other device"))
}
