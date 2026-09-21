import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func independentTickets() throws {
    var state = CompletionGrace()
    state.begin("lens")
    state.begin("chart")
    let one = try #require(state.token("lens"))
    let two = try #require(state.token("chart"))
    state.expire("chart",ticket: one)
    #expect(state.token("chart") == two)
    state.undo("lens")
    #expect(state.token("lens") == nil && state.token("chart") == two)
}
