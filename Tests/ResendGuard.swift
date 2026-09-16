import Foundation
import Testing
@testable import RungCore

@Test func requireInboundEvidence() {
    var state = SyncProgress()
    let t = Date(timeIntervalSince1970: 10)
    state.sent.finish(at: t, failure: nil)
    #expect(!state.readyForResend)
    state.received.finish(at: t, failure: "refused")
    #expect(!state.readyForResend)
    state.received.finish(at: t.addingTimeInterval(2), failure: nil)
    #expect(state.readyForResend)
    state.sent.finish(at: t.addingTimeInterval(3), failure: "failed")
    #expect(!state.readyForResend)
}
