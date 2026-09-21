import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func pruneOnlyOwned() throws {
    let fm = FileManager.default
    let dir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try fm.createDirectory(at: dir, withIntermediateDirectories: false)
    defer { try? fm.removeItem(at: dir) }
    let kept = UUID().uuidString + ".img"
    let stale = UUID().uuidString + ".pdf"
    let folder = UUID().uuidString + ".img"
    try fm.createDirectory(at: dir.appendingPathComponent(folder),withIntermediateDirectories: false)
    for n in [kept, stale, "notes.txt"] { try Data([1]).write(to: dir.appendingPathComponent(n)) }
    AttachmentStore.prune(in: dir, files: [kept,stale,folder,"notes.txt"], keeping: [kept])
    let remaining = try fm.contentsOfDirectory(atPath: dir.path)
    #expect(Set(remaining) == [kept,folder,"notes.txt"])
}
