import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func nestedMedia() throws {
    let wire: [[String: Any]] = [["content": [
        ["type":"tool_result","tool_use_id":"fixture","content":[["type":"image","source":"SAMPLE_BYTES"]]],
        ["type":"image_url","image_url":["url":"SAMPLE_BYTES"]]
    ]]]
    let bytes = try #require(ThreadStore.encode(wire: wire))
    let text = String(decoding: bytes, as: UTF8.self)
    #expect(!text.contains("SAMPLE_BYTES") && text.contains("fixture"))
}
