import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func threadReadback() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    let thread = Conversation(title: "Dome checks")
    thread.refCounter = 9
    thread.wireData = ThreadStore.encode(wire: [["content":[["type":"image","source":"LOCAL_ONLY"]]]])
    context.insert(thread)
    try context.save()
    let reader = ModelContext(container)
    let rows = try reader.fetch(FetchDescriptor<Conversation>())
    let saved = try #require(rows.first)
    let data = try #require(saved.wireData)
    #expect(saved.refCounter == 9 && saved.displayTitle == "Dome checks")
    #expect(!String(decoding: data, as: UTF8.self).contains("LOCAL_ONLY"))
}
