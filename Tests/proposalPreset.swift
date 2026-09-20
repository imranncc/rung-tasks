import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func proposalPreset() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    let n = ChangeApplier.apply([AssistChange(kind: .createLadder, title: "Bad", minutes: [-1]),
                                 AssistChange(kind: .createLadder, title: "Short", minutes: [0,15,15])], in: context)
    let presets = try context.fetch(FetchDescriptor<LadderPreset>())
    #expect(n == 1 && presets.count == 1 && presets.first?.minutes == [15,0])
}
