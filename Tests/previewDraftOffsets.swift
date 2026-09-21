import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func previewDraftOffsets() throws {
    var draft = DueDraft()
    draft.ladderMinutes = [-1,15,15,120]
    let row = TaskItem(title: "Dome")
    draft.apply(to: row)
    #expect(draft.summary == "2h · 15m")
    #expect(row.reminderMinutes == [120,15])
}
