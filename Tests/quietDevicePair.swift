import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func quietDevicePair() throws {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: RungStore.schema, configurations: config)
    let context = ModelContext(container)
    let other = try ModelContainer(for: RungStore.schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
    let peer = ModelContext(other)
    let row = TaskItem(title: "Mirror", dueDate: Date(timeIntervalSince1970: 1800000000))
    row.uid = "mirror"
    row.triggers = [.oneHour]
    context.insert(row)
    try context.save()
    let untouched = try peer.fetchCount(FetchDescriptor<TaskItem>())
    #expect(untouched == 0)
    let copy = TaskItem(title: row.title, dueDate: row.dueDate)
    copy.uid = row.uid
    copy.reminderMinutes = row.reminderMinutes
    peer.insert(copy)
    try peer.save()
    let changed = WidgetAction.toggle(uid: "mirror", in: peer)
    #expect(changed && !row.isCompleted && copy.isCompleted)
    row.isCompleted = copy.isCompleted
    row.completedAt = copy.completedAt
    try context.save()
    let reader = ModelContext(container)
    let saved = try reader.fetch(FetchDescriptor<TaskItem>())
    #expect(saved.first?.completedAt == copy.completedAt && copy.completedAt != nil)
    #expect(NotificationScheduler.window(from: saved, now: Date(timeIntervalSince1970: 100)).isEmpty)
}
