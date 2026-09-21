import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func ambiguousPreset() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    context.insert(LadderPreset(name: "Short", minutes: [30]))
    context.insert(LadderPreset(name: "SHORT", minutes: [60]))
    let n = ChangeApplier.apply([AssistChange(kind: .createTask,title: "Lens",ladder: "short"),
                                 AssistChange(kind: .createTask,title: "Dome",ladder: "missing"),
                                 AssistChange(kind: .createTask,title: "Chart",ladder: "short",reminders: [5])], in: context)
    let saved = try context.fetch(FetchDescriptor<TaskItem>())
    #expect(n == 1 && saved.first?.title == "Chart" && saved.first?.reminderMinutes == [5])
}
