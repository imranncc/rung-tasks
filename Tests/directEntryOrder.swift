import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func directEntryOrder() throws {
    let now = Date(timeIntervalSince1970: 100)
    let rows = ["b","a"].map { Entry.Item(id: $0,title: "Lens",due: now,allDay: false) }
    for input in [rows,Array(rows.reversed())] {
        let entry = Entry(date: now,items: input,total: 2)
        #expect(entry.items.map(\.id) == ["a","b"])
    }
}
