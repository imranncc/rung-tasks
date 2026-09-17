import Foundation
import Testing
@testable import RungCore

@Test func oppositeDirectionCannotClearFailure() throws {
    var state = SyncProgress()
    let t = Date(timeIntervalSince1970: 100)
    state.sent.finish(at: t, failure: "schema")
    state.received.finish(at: t, failure: nil)
    #expect(state.sent.success == nil)
    #expect(state.received.success == t)
    #expect(state.problem == "Send: schema")
    let bytes = try JSONEncoder().encode(state)
    var restored = try JSONDecoder().decode(SyncProgress.self, from: bytes)
    #expect(restored == state)
    restored.sent.finish(at: t.addingTimeInterval(2), failure: nil)
    restored.sent.finish(at: t.addingTimeInterval(1), failure: "late")
    #expect(restored.problem == nil)
}
