import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func durableRepair() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder,withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: folder) }
    func open() throws -> ModelContainer {
        let cfg = ModelConfiguration(schema: RungStore.schema, url: folder.appendingPathComponent("demo.store"), cloudKitDatabase: .none)
        return try ModelContainer(for: RungStore.schema, configurations: cfg)
    }
    try autoreleasepool {
        let c = ModelContext(try open())
        for (name,title) in [("Dome","Align"),(" dome ","Cover")] {
            let board = Board(name: name)
            c.insert(board)
            c.insert(TaskItem(title: title, board: board))
        }
        try c.save()
        let result = Reconcile.run(in: c)
        #expect(result.boardsMerged == 1)
    }
    let reader = ModelContext(try open())
    let boards = try reader.fetch(FetchDescriptor<Board>())
    let rows = try reader.fetch(FetchDescriptor<TaskItem>())
    #expect(boards.count == 1 && rows.count == 2)
    #expect(rows.allSatisfy { $0.board === boards.first })
    let next = Reconcile.run(in: reader)
    #expect(next.isEmpty)
}
