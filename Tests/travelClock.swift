import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func travelClock() throws {
    for (zone, hours) in [("America/Toronto",23),("UTC",24)] {
        let start = Date(timeIntervalSince1970: 1772892000)
        let t = TaskItem(title: "Lunar pass", dueDate: start)
        t.timeZoneID = zone
        t.repeatRule = .daily
        let advanced = t.completeOrRecur()
        #expect(advanced)
        #expect(t.dueDate == start + Double(hours * 3600))
    }
}
