import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func pinnedTrigger() throws {
    let clock = ISO8601DateFormatter()
    for iso in ["2030-11-03T05:30:00Z","2030-11-03T06:30:00Z"] {
        let instant = try #require(clock.date(from: iso))
        let item = NotificationScheduler.Item(identifier: "lens~0", title: "Lens", body: "Due", fireDate: instant, isFinalCall: true)
        let trigger = try #require(item.makeRequest().trigger as? UNCalendarNotificationTrigger)
        #expect(trigger.dateComponents.timeZone?.secondsFromGMT() == 0)
        #expect(trigger.dateComponents.date == instant)
        #expect(!trigger.repeats)
    }
}
