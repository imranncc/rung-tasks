import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func widgetConflictRows() throws {
    let now = Date(timeIntervalSince1970: 100)
    let a = TaskItem(title: "A", dueDate: now)
    let b = TaskItem(title: "B", dueDate: now)
    b.uid = a.uid
    let c = TaskItem(title: "C", dueDate: now + 30)
    let result = WidgetData.project([a,b,c],limit: 1,options: .init(),now: now)
    #expect(result.total == 3)
    #expect(result.items.map(\.id) == [c.uid])
}
