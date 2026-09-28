import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import RungCore

@Test @MainActor func resendRollback() throws {
    enum Fault: Error { case full }
    let a = TaskItem(title: "Lens"), b = TaskItem(title: "Chart")
    let t = Date(timeIntervalSince1970: 10)
    a.modifiedAt = t
    b.modifiedAt = t + 1
    do {
        try CloudSync.commitResend([a, b], at: t + 2) {
            #expect(a.modifiedAt == t + 2 && b.modifiedAt == t + 2)
            throw Fault.full
        }
        Issue.record("Missing save error")
    } catch Fault.full {}
    #expect(a.modifiedAt == t && b.modifiedAt == t + 1)
    #expect(a.title == "Lens")
    try CloudSync.commitResend([a, b], at: t + 3) {}
    #expect(a.modifiedAt == t + 3 && b.modifiedAt == t + 3)
}
