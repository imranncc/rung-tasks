import Testing
import Foundation
import SwiftData
@testable import RungCore

/// The second copy of a task.
///
/// Reconcile collapsed duplicate lists and tags from the day it was written,
/// but left duplicate TASKS alone - and the task is the row a person actually
/// reads. The sidebar said Inbox once and the list under it said "Submit Team
/// Charter" twice. Same cause as the rest: two devices writing either side of
/// a first CloudKit import.
@Suite(.serialized)
struct ReconcileTaskTests {

    private func store() throws -> ModelContext {
        let container = try ModelContainer(
            for: RungStore.schema,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        return ModelContext(container)
    }

    private func titles(_ context: ModelContext) -> [String] {
        ((try? context.fetch(FetchDescriptor<TaskItem>())) ?? []).map(\.title).sorted()
    }

    @Test("Two rows that read identically collapse to one")
    func identicalTasksMerge() throws {
        let context = try store()
        let due = Date(timeIntervalSince1970: 1_790_000_000)
        for _ in 0..<2 {
            context.insert(TaskItem(title: "Submit Team Charter", dueDate: due))
        }

        let result = Reconcile.run(in: context)
        #expect(result.tasksMerged == 1)
        #expect(titles(context) == ["Submit Team Charter"])
    }

    @Test("The same title on two different days is two pieces of work")
    func sameTitleDifferentDayIsNotADuplicate() throws {
        let context = try store()
        context.insert(TaskItem(title: "Weekly reading",
                                dueDate: Date(timeIntervalSince1970: 1_790_000_000)))
        context.insert(TaskItem(title: "Weekly reading",
                                dueDate: Date(timeIntervalSince1970: 1_790_600_000)))

        // The cheap version of this check is "same title, delete one", and it
        // would quietly eat half a term of a repeating deadline.
        #expect(Reconcile.run(in: context).tasksMerged == 0)
        #expect(titles(context).count == 2)
    }

    @Test("A duplicate uid collapses whatever else drifted")
    func sharedUidMerges() throws {
        let context = try store()
        let a = TaskItem(title: "Quiz 1", dueDate: Date(timeIntervalSince1970: 1_790_000_000))
        let b = TaskItem(title: "Quiz 1 (edited elsewhere)",
                         dueDate: Date(timeIntervalSince1970: 1_790_100_000))
        b.uid = a.uid
        context.insert(a); context.insert(b)

        #expect(Reconcile.run(in: context).tasksMerged == 1)
        #expect(titles(context).count == 1)
    }

    @Test("The copy carrying more survives")
    func theRicherCopyWins() throws {
        let context = try store()
        let due = Date(timeIntervalSince1970: 1_790_000_000)
        let bare = TaskItem(title: "Submit Team Charter", dueDate: due)
        let full = TaskItem(title: "Submit Team Charter", dueDate: due)
        full.notes = "Signed copy goes in the Avenue dropbox."
        context.insert(bare); context.insert(full)

        #expect(Reconcile.run(in: context).tasksMerged == 1)
        let left = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
        #expect(left.count == 1)
        #expect(left.first?.notes.isEmpty == false, "the copy with notes should be the survivor")
    }

    @Test("Finished work is left alone")
    func completedTasksAreNotMerged() throws {
        let context = try store()
        let due = Date(timeIntervalSince1970: 1_790_000_000)
        for _ in 0..<2 {
            let t = TaskItem(title: "Weekly reading", dueDate: due)
            t.isCompleted = true
            t.completedAt = due
            context.insert(t)
        }

        // Having done the same thing twice is a record, not a duplicate.
        #expect(Reconcile.run(in: context).tasksMerged == 0)
        #expect(titles(context).count == 2)
    }

    @Test("A tag only the loser carried moves to the survivor")
    func tagsAreCarriedOver() throws {
        let context = try store()
        let due = Date(timeIntervalSince1970: 1_790_000_000)
        let course = Tag(name: "ROBOTICS 4Z09")
        context.insert(course)

        let keeper = TaskItem(title: "Assignment 1", dueDate: due)
        keeper.notes = "the richer copy"
        let loser = TaskItem(title: "Assignment 1", dueDate: due)
        loser.tags = [course]
        context.insert(keeper); context.insert(loser)

        #expect(Reconcile.run(in: context).tasksMerged == 1)
        let left = ((try? context.fetch(FetchDescriptor<TaskItem>())) ?? []).first
        #expect(left?.tags?.map(\.name) == ["ROBOTICS 4Z09"])
    }

    @Test("A run that would empty the list refuses and says so")
    func aRunawayMergeIsRefused() throws {
        let context = try store()
        let due = Date(timeIntervalSince1970: 1_790_000_000)
        // Forty rows that all look identical is not forty duplicates, it is a
        // key that has stopped discriminating. The repair runs unattended on
        // every launch against the only copy of a term's deadlines, so the
        // safe answer is to do nothing.
        for _ in 0..<40 {
            context.insert(TaskItem(title: "Submit Team Charter", dueDate: due))
        }

        #expect(Reconcile.run(in: context).tasksMerged == 0)
        #expect(titles(context).count == 40, "nothing should have been deleted")
    }

    @Test("A handful of duplicates is still under the ceiling")
    func normalDuplicationStillMerges() throws {
        let context = try store()
        // Thirty real tasks with three duplicates among them: well within what
        // a bad sync produces, and nothing like a key collapse.
        for i in 0..<30 {
            context.insert(TaskItem(title: "Task \(i)",
                                    dueDate: Date(timeIntervalSince1970: 1_790_000_000 + Double(i) * 86_400)))
        }
        for i in 0..<3 {
            context.insert(TaskItem(title: "Task \(i)",
                                    dueDate: Date(timeIntervalSince1970: 1_790_000_000 + Double(i) * 86_400)))
        }

        #expect(Reconcile.run(in: context).tasksMerged == 3)
        #expect(titles(context).count == 30)
    }

    @Test("A clean store is left exactly as it was")
    func nothingToDoIsANoOp() throws {
        let context = try store()
        context.insert(TaskItem(title: "Quiz 1", dueDate: Date()))
        context.insert(TaskItem(title: "Quiz 2", dueDate: Date()))

        // This now runs on every launch, so doing nothing has to be free and
        // harmless.
        let result = Reconcile.run(in: context)
        #expect(result.tasksMerged == 0)
        #expect(result.isEmpty)
        #expect(titles(context).count == 2)
    }
}
