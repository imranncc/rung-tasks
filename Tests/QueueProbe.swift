import Foundation
import Testing
@testable import RungCore

import SQLite3

@Test func unknownQueueIsNotZero() throws {
    let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: path) }
    #expect(CloudSync.countPending(at: path) == nil)
    var db: OpaquePointer?
    guard sqlite3_open(path.path, &db) == SQLITE_OK else { throw CocoaError(.fileWriteUnknown) }
    defer { sqlite3_close(db) }
    #expect(CloudSync.countPending(at: path) == nil)
    #expect(sqlite3_exec(db, "CREATE TABLE ANSCKRECORDMETADATA (ZNEEDSUPLOAD INTEGER)", nil, nil, nil) == SQLITE_OK)
    #expect(CloudSync.countPending(at: path) == 0)
    #expect(sqlite3_exec(db, "INSERT INTO ANSCKRECORDMETADATA VALUES (1),(0),(1)", nil, nil, nil) == SQLITE_OK)
    #expect(CloudSync.countPending(at: path) == 2)
}
