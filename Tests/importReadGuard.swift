import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func importReadGuard() throws {
    let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    let source = try String(contentsOf: dir.appendingPathComponent("Shared/Import/TaskImport.swift"), encoding: .utf8)
    let guardStart = try #require(source.range(of: "guard let existing = try?"))
    let write = try #require(source.range(of: "context.insert("))
    let guardBody = source[guardStart.lowerBound..<write.lowerBound]
    #expect(guardBody.components(separatedBy: "context.fetch(").count == 5)
    #expect(guardBody.contains("No import attempted."))
}
