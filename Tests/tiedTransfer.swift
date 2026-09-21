import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func tiedTransfer() throws {
    let end = Date(timeIntervalSince1970: 5)
    var lane = SyncProgress.Lane()
    lane.finish(at: end, failure: "quota")
    lane.finish(at: end, failure: nil)
    #expect(lane.failure == "quota" && lane.success == nil)
    lane.finish(at: end + 1, failure: nil)
    #expect(lane.failure == nil && lane.success == end + 1)
}
