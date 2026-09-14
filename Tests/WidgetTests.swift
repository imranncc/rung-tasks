import Testing
import Foundation
import SwiftData
import WidgetKit
@testable import RungCore

/// The widget as something you act on, not just read.
///
/// The complaint that produced it: "it shows up like a checklist and I can
/// interact with it directly". A checkbox that draws correctly and does
/// nothing is the same widget as before with extra steps, and the drawing is
/// the half a snapshot can already prove. This is the other half.
@Suite(.serialized)
struct WidgetTests {

    private func store() throws -> ModelContext {
        let container = try ModelContainer(
            for: RungStore.schema,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        return ModelContext(container)
    }

    private func remaining(_ context: ModelContext) -> [TaskItem] {
        ((try? context.fetch(FetchDescriptor<TaskItem>())) ?? [])
            .filter { !$0.isCompleted }
    }

    // MARK: Ticking one off

    @Test("A tap completes the task the row was drawn from, and only that one")
    func completesByUid() throws {
        let context = try store()
        let a = TaskItem(title: "Submit Team Charter", dueDate: .now)
        let b = TaskItem(title: "Submit Project Approval Form", dueDate: .now)
        context.insert(a); context.insert(b)

        #expect(WidgetAction.toggle(uid: a.uid, in: context))
        #expect(a.isCompleted)
        #expect(!b.isCompleted)
        #expect(remaining(context).map(\.title) == ["Submit Project Approval Form"])
    }

    @Test("A row whose task has since gone is a no-op, not a crash")
    func missingUidDoesNothing() throws {
        let context = try store()
        context.insert(TaskItem(title: "Mind Map", dueDate: .now))

        // The widget's timeline can be minutes stale: the uid on screen may
        // name a task deleted on another device since the last render.
        #expect(!WidgetAction.toggle(uid: "not-a-task", in: context))
        #expect(!WidgetAction.toggle(uid: "", in: context))
        #expect(remaining(context).count == 1)
    }

    @Test("A repeating task rolls forward from the widget rather than closing")
    func repeatingTaskRecurs() throws {
        let context = try store()
        let due = Date(timeIntervalSinceNow: 3600)
        let task = TaskItem(title: "Weekly reading", dueDate: due)
        task.repeatRule = .weekly
        context.insert(task)

        #expect(WidgetAction.toggle(uid: task.uid, in: context))
        #expect(!task.isCompleted, "a repeat should survive being ticked")
        #expect((task.dueDate ?? due) > due, "and should have moved on")
    }

    @Test("Tapping a ticked row puts it back")
    func togglingTwiceRestores() throws {
        let context = try store()
        let task = TaskItem(title: "Submit Team Charter", dueDate: .now)
        context.insert(task)

        // The row stays on screen after it is ticked, so the same tap has to
        // undo it: otherwise a mis-tap on a home screen costs a trip into
        // the app to find where the task went.
        #expect(WidgetAction.toggle(uid: task.uid, in: context))
        #expect(task.isCompleted)

        #expect(WidgetAction.toggle(uid: task.uid, in: context))
        #expect(!task.isCompleted)
        #expect(task.completedAt == nil)
        #expect(remaining(context).count == 1)
    }

    @Test("Ticking stamps the task so the change travels")
    func completionIsTimestamped() throws {
        let context = try store()
        let task = TaskItem(title: "Quiz 5", dueDate: .now)
        task.modifiedAt = Date(timeIntervalSince1970: 0)
        context.insert(task)

        // Sync and the notification refresh both key off modifiedAt. A widget
        // write that forgets it is a task that ticks here and comes back on
        // the phone.
        #expect(WidgetAction.toggle(uid: task.uid, in: context))
        #expect(task.modifiedAt.timeIntervalSince1970 > 0)
    }

    // MARK: What a render is built from

    @Test("Rows per size are the measured ones, small to large")
    func rowCountsGrowWithTheFrame() {
        let small  = WidgetLayout.rows(for: .systemSmall)
        let medium = WidgetLayout.rows(for: .systemMedium)
        let large  = WidgetLayout.rows(for: .systemLarge)
        #expect(small <= medium)
        #expect(medium < large)
        #expect(small >= 3)
    }

    @Test("Bigger text means fewer rows, not a clipped one")
    func textSizeChangesTheRowCount() {
        let smallText = WidgetLayout.rows(for: .systemLarge, size: .small)
        let normal    = WidgetLayout.rows(for: .systemLarge, size: .medium)
        let bigText   = WidgetLayout.rows(for: .systemLarge, size: .large)

        // Leaving the count fixed while the type grows is precisely how the
        // bottom row ends up sliced in half.
        #expect(bigText < normal)
        #expect(normal <= smallText)
        #expect(bigText >= 1)
    }

    @Test("Even the largest text on the smallest widget keeps a row")
    func neverZeroRows() {
        for family in [WidgetFamily.systemSmall, .systemMedium, .systemLarge] {
            for size in [WidgetTextSize.small, .medium, .large] {
                #expect(WidgetLayout.rows(for: family, size: size) >= 1)
            }
        }
    }

    @Test("The heading follows the chosen list")
    func headingFollowsScope() {
        for scope in [WidgetScope.upcoming, .today, .next7, .inbox] {
            let entry = Entry(date: .now, items: [], total: 0,
                              options: WidgetOptions(scope: scope))
            #expect(entry.title == scope.title)
            #expect(!entry.title.isEmpty)
        }
    }
    // MARK: Completed rows

    @Test("A completed row sinks below everything still outstanding")
    func completedSinks() {
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        let entry = Entry(date: now, items: [
            .init(id: "done-early", title: "Ticked off", due: now.addingTimeInterval(-86_400),
                  allDay: false, done: true),
            .init(id: "late", title: "Overdue", due: now.addingTimeInterval(-3_600),
                  allDay: false, done: false),
            .init(id: "soon", title: "Later today", due: now.addingTimeInterval(3_600),
                  allDay: false, done: false),
        ], total: 2)

        // Earliest due first among the living, and the finished one last -
        // even though its date is the earliest of the three.
        #expect(entry.items.map(\.id) == ["late", "soon", "done-early"])
    }

    @Test("Show Completed is off by default, so a ticked task leaves the list")
    func completedHiddenByDefault() {
        #expect(WidgetOptions().showCompleted == false)
    }

}
