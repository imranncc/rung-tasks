import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func driftedQueue() throws {
    let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: path) }
    var db: OpaquePointer?
    guard sqlite3_open(path.path, &db) == SQLITE_OK else { throw CocoaError(.fileWriteUnknown) }
    defer { sqlite3_close(db) }
    let sql = "CREATE TABLE ANSCKRECORDMETADATA (ZNEEDSUPLOAD INTEGER); INSERT INTO ANSCKRECORDMETADATA VALUES (2),(NULL)"
    let rc = sqlite3_exec(db,sql,nil,nil,nil)
    #expect(rc == SQLITE_OK)
    #expect(CloudSync.countPending(at: path) == nil)
}
