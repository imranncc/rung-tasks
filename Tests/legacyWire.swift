import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func legacyWire() throws {
    let old: [[String: Any]] = [["content": [["type":"document","source":"OLD_PAYLOAD"]]]]
    let bytes = try JSONSerialization.data(withJSONObject: old)
    let restored = ThreadStore.decodeWire(bytes)
    #expect(restored.count == 1)
    #expect(!String(describing: restored).contains("OLD_PAYLOAD"))
}
