import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func longLeadLabels() throws {
    let lead = Trigger(minutesBefore: 1501)
    #expect(lead.label == "1d 1h 1m early")
    #expect(lead.shortLabel == "25h1m")
    #expect(Trigger(minutesBefore: 1441).shortLabel != Trigger(minutesBefore: 1440).shortLabel)
}
