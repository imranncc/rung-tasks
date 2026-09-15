import Testing
import Foundation
import SwiftData
import UserNotifications
@testable import RungCore

/// Ticking a task off has to make it go away - from Notification Center and
/// from the widget. Both used to leave it behind: delivered reminders were
/// never cleared, and a ticked widget row lingered for an hour or more.
@Suite(.serialized)
struct CompletionClearsTests {

    private func store() throws -> ModelContext {
        let container = try ModelContainer(
            for: RungStore.schema,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        return ModelContext(container)
    }

    private func request(_ uid: String, _ suffix: String = "60") -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.userInfo["uid"] = uid
        return UNNotificationRequest(identifier: "\(uid)~\(suffix)", content: content, trigger: nil)
    }

    @Test("A delivered reminder for a finished task is cleared")
    func finishedTaskCleared() {
        #expect(NotificationScheduler.isFinished(request("gone"), delivered: .now, open: [:]))
    }

    @Test("A delivered reminder for a task still owed stays")
    func openTaskKept() {
        let due = Date(timeIntervalSinceNow: 1800)
        let task = TaskItem(title: "Quiz", dueDate: due)
        task.reminderMinutes = [60, 1440]
        let fired = due.addingTimeInterval(-3600)
        #expect(!NotificationScheduler.isFinished(request(task.uid), delivered: fired,
                                                  open: [task.uid: task]))
    }

    @Test("A repeat that rolled forward clears the last occurrence's reminders")
    func rolledForwardCleared() {
        let due = Date(timeIntervalSinceNow: 7 * 86_400)
        let task = TaskItem(title: "Lab report", dueDate: due)
        task.reminderMinutes = [60, 1440]
        let lastWeek = Date(timeIntervalSinceNow: -3600)
        #expect(NotificationScheduler.isFinished(request(task.uid), delivered: lastWeek,
                                                 open: [task.uid: task]))
    }

    @Test("A ticked row leaves the widget within seconds, even with Show Completed on")
    func tickedRowClears() throws {
        let context = try store()
        let a = TaskItem(title: "Mind Map", dueDate: .now.addingTimeInterval(3600))
        context.insert(a); try context.save()
        #expect(WidgetAction.toggle(uid: a.uid, in: context))
        let completed = try #require(a.completedAt)
        #expect(WidgetAction.completedGrace <= 10)

        let clears = completed.addingTimeInterval(WidgetAction.completedGrace)
        let options = WidgetOptions(scope: .upcoming, showCompleted: true)
        #expect(Entry(date: .now, items: [], total: 0, options: options, clearsAt: clears)
                    .clearsAt == clears)
    }
}
