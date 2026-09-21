import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func inboxScope() throws {
    let now = Date(timeIntervalSince1970: 100)
    let board = Board(name: "Open", isInbox: true)
    let other = Board(name: "Archive")
    let items = [TaskItem(title: "Loose", dueDate: now),
                 TaskItem(title: "Filed", dueDate: now+1, board: board),
                 TaskItem(title: "Elsewhere", dueDate: now+2, board: other),
                 TaskItem(title: "No date")]
    let entry = WidgetData.project(items,limit: 4,options: .init(scope: .inbox),now: now)
    #expect(entry.items.map(\.title) == ["Loose","Filed"])
    #expect(entry.total == 2 && entry.title == "Inbox")
}
