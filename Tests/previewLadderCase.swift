import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func previewLadderCase() throws {
    let c = AssistChange(kind: .createTask, title: "Lens", ladder: "short")
    #expect(ReminderResolver.minutes(for: c, ladders: ["Short":[15,15,0]]) == [15,0])
    #expect(ReminderResolver.minutes(for: c, ladders: ["Short":[15],"SHORT":[60]]).isEmpty)
}
