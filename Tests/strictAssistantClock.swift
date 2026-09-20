import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func strictAssistantClock() throws {
    let zone = try #require(TimeZone(identifier: "America/Toronto"))
    for bad in ["2026-03-08T02:30","2026-06-01T9:5","2026-02-29"] {
        #expect(AssistChange.date(from: bad, zone: zone) == nil)
    }
    #expect(AssistChange.date(from: "2026-03-08T03:30", zone: zone) != nil)
}
