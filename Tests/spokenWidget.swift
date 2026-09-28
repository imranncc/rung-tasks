import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import RungCore

@Test @MainActor func spokenWidget() throws {
    #expect(WidgetAction.spokenAction(title: "  Align lens ", done: false) == "Complete Align lens")
    #expect(WidgetAction.spokenAction(title: "Align lens", done: true) == "Reopen Align lens")
    #expect(WidgetAction.spokenAction(title: "  ", done: true) == "Reopen task")
}
