import Foundation
import Testing
@testable import RungCore

@Test func undoThenCompleteAgain() throws {
    var state = CompletionGrace()
    state.begin("dome")
    let early = try #require(state.token("dome"))
    state.undo("dome")
    state.begin("dome")
    let later = try #require(state.token("dome"))
    state.expire("dome", ticket: early)
    #expect(state.token("dome") == later)
    state.expire("dome", ticket: later)
    #expect(state.token("dome") == nil)
}
