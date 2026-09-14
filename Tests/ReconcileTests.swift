import Testing
import Foundation
import SwiftData
@testable import RungCore

/// Two devices each seeded a fresh store before CloudKit's first import landed,
/// so the account ended up with two Inboxes and ten ladders. These tests pin the
/// repair: nothing the person created may be lost, and two devices running it at
/// the same moment must agree on which copy survives.
@Suite(.serialized)
struct ReconcileTests {

    @MainActor
    private func emptyStore() throws -> ModelContext {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        return ModelContext(try ModelContainer(for: RungStore.schema, configurations: config))
    }

    /// The exact shape of the bug: two independent seedings of the same account.
    @MainActor
    private func seedTwice(_ context: ModelContext) {
        for _ in 0..<2 {
            context.insert(Board(name: "Inbox", symbol: "tray", colorHex: "#5B6976",
                                 sortIndex: 0, isInbox: true))
            context.insert(Board(name: "Personal", symbol: "house", colorHex: "#D9730D", sortIndex: 1))
            context.insert(Board(name: "School", symbol: "book", colorHex: "#2C6FD1", sortIndex: 2))
            for preset in LadderPreset.builtIns { context.insert(preset) }
        }
        try? context.save()
    }

    private func boards(_ c: ModelContext) -> [Board] {
        (try? c.fetch(FetchDescriptor<Board>())) ?? []
    }
    private func ladders(_ c: ModelContext) -> [LadderPreset] {
        (try? c.fetch(FetchDescriptor<LadderPreset>())) ?? []
    }
    private func tasks(_ c: ModelContext) -> [TaskItem] {
        (try? c.fetch(FetchDescriptor<TaskItem>())) ?? []
    }

    @MainActor
    @Test("Two seedings collapse back to one of each")
    func collapsesDoubleSeed() throws {
        let context = try emptyStore()
        seedTwice(context)
        #expect(boards(context).count == 6)
        #expect(ladders(context).count == 10)

        let result = Reconcile.run(in: context)

        #expect(boards(context).count == 3)
        #expect(ladders(context).count == 5)
        #expect(result.boardsMerged == 3)
        #expect(result.laddersMerged == 5)
        #expect(Set(boards(context).map(\.name)) == ["Inbox", "Personal", "School"])
        #expect(boards(context).filter(\.isInbox).count == 1)
    }

    /// Identical seeded copies carry nothing to tell them apart, so the number
    /// of tasks decides it: the copy being used is the copy that lives. Sorting
    /// on the signature alone left the choice to local fetch order, and two
    /// devices choosing differently would delete each other and take the list
    /// with them.
    @MainActor
    @Test("The copy holding the tasks is the one that survives")
    func busiestListSurvives() throws {
        let context = try emptyStore()
        let empty = Board(name: "School", symbol: "book", colorHex: "#2C6FD1", sortIndex: 2)
        let used = Board(name: "School", symbol: "book", colorHex: "#2C6FD1", sortIndex: 2)
        context.insert(empty); context.insert(used)
        for title in ["Lab 3", "Quiz 4", "Reflection 2"] {
            context.insert(TaskItem(title: title, dueDate: .now, board: used))
        }
        try? context.save()

        let result = Reconcile.run(in: context)

        #expect(boards(context).count == 1)
        #expect(tasks(context).count == 3)
        #expect(result.tasksMoved == 0, "the busy copy should have been kept, so nothing moved")
        let survivor = try #require(boards(context).first)
        #expect(tasks(context).allSatisfy { $0.board === survivor })
    }

    @MainActor
    @Test("Tasks spread across both copies end up together on one")
    func tasksFollowTheirList() throws {
        let context = try emptyStore()
        let a = Board(name: "School", symbol: "book", colorHex: "#2C6FD1", sortIndex: 2)
        let b = Board(name: "School", symbol: "book", colorHex: "#2C6FD1", sortIndex: 2)
        context.insert(a); context.insert(b)
        for title in ["Lab 3", "Quiz 4", "Reflection 2"] {
            context.insert(TaskItem(title: title, dueDate: .now, board: a))
        }
        context.insert(TaskItem(title: "Reflection 3", dueDate: .now, board: b))
        try? context.save()

        let result = Reconcile.run(in: context)

        #expect(boards(context).count == 1)
        #expect(tasks(context).count == 4)
        #expect(result.tasksMoved == 1, "only the smaller copy should have given up its task")
        let survivor = try #require(boards(context).first)
        #expect(tasks(context).allSatisfy { $0.board === survivor })
    }

    @MainActor
    @Test("A duplicated course tag keeps every task tagged, exactly once")
    func tagsMergeWithoutLosingTasks() throws {
        let context = try emptyStore()
        let keep = Tag(name: "ROBOTICS 4Z09", colorHex: "#2C6FD1", sortIndex: 0)
        let drop = Tag(name: "ROBOTICS 4Z09", colorHex: "#2C6FD1", sortIndex: 0)
        context.insert(keep); context.insert(drop)

        let a = TaskItem(title: "A1"); a.tags = [drop]
        let b = TaskItem(title: "A2"); b.tags = [keep]
        let c = TaskItem(title: "A3"); c.tags = [keep, drop]
        for t in [a, b, c] { context.insert(t) }
        try? context.save()

        _ = Reconcile.run(in: context)

        let tags = (try? context.fetch(FetchDescriptor<RungCore.Tag>())) ?? []
        #expect(tags.count == 1)
        #expect(tasks(context).count == 3)
        for task in tasks(context) {
            #expect((task.tags ?? []).count == 1, "\(task.title) has \((task.tags ?? []).count) tags")
        }
    }

    @MainActor
    @Test("A clean account is left completely alone")
    func cleanAccountUntouched() throws {
        let context = try emptyStore()
        context.insert(Board(name: "Inbox", sortIndex: 0, isInbox: true))
        context.insert(Board(name: "School", sortIndex: 1))
        for preset in LadderPreset.builtIns { context.insert(preset) }
        let task = TaskItem(title: "Lab 3", dueDate: .now)
        context.insert(task)
        try? context.save()

        let result = Reconcile.run(in: context)

        #expect(result.isEmpty)
        #expect(result.tasksMoved == 0)
        #expect(boards(context).count == 2)
        #expect(ladders(context).count == 5)
        #expect(tasks(context).count == 1)
    }

    @MainActor
    @Test("Running it twice is the same as running it once")
    func repairIsIdempotent() throws {
        let context = try emptyStore()
        seedTwice(context)
        _ = Reconcile.run(in: context)
        let second = Reconcile.run(in: context)
        #expect(second.isEmpty)
        #expect(boards(context).count == 3)
        #expect(ladders(context).count == 5)
    }

    /// Two devices repair at the same moment. If they disagree about which copy
    /// to keep they delete each other's survivor and the list is gone, so the
    /// choice has to come from the rows themselves.
    @MainActor
    @Test("Both devices keep the same copy")
    func survivorIsChosenIdentically() throws {
        func survivingSortIndexes(reversed: Bool) throws -> [String] {
            let context = try emptyStore()
            var made: [Board] = [
                Board(name: "School", symbol: "book", colorHex: "#2C6FD1", sortIndex: 2),
                Board(name: "School", symbol: "graduationcap", colorHex: "#1B7355", sortIndex: 4),
                Board(name: "School", symbol: "book", colorHex: "#AAAAAA", sortIndex: 2),
            ]
            if reversed { made.reverse() }
            for board in made { context.insert(board) }
            try? context.save()
            _ = Reconcile.run(in: context)
            return boards(context).map { "\($0.sortIndex)|\($0.symbol)|\($0.colorHex)" }
        }
        let forwards = try survivingSortIndexes(reversed: false)
        let backwards = try survivingSortIndexes(reversed: true)
        #expect(forwards.count == 1)
        #expect(forwards == backwards)
    }

    @MainActor
    @Test("Names differing only in case or spacing are the same list")
    func namesAreComparedTheWayAPersonReadsThem() throws {
        let context = try emptyStore()
        for name in ["School", "school", " School ", "SCHOOL"] {
            context.insert(Board(name: name, sortIndex: 1))
        }
        try? context.save()
        _ = Reconcile.run(in: context)
        #expect(boards(context).count == 1)
    }

    @MainActor
    @Test("A list the person made themselves is never merged into a seeded one")
    func distinctListsSurvive() throws {
        let context = try emptyStore()
        context.insert(Board(name: "Inbox", sortIndex: 0, isInbox: true))
        context.insert(Board(name: "School", sortIndex: 1))
        context.insert(Board(name: "Applications", sortIndex: 2))
        context.insert(Board(name: "TA", sortIndex: 3))
        try? context.save()
        _ = Reconcile.run(in: context)
        #expect(boards(context).count == 4)
    }
    // MARK: Ladder references

    @MainActor
    @Test("The old id form of ladderID is rewritten to the display name")
    func ladderIdsAreNormalised() throws {
        let context = try emptyStore()
        let task = TaskItem(title: "Imported with a ladder")
        task.reminderMinutes = Ladder.assignment.triggers.map(\.minutesBefore)
        // What apply(_ ladder:) used to write, and what is sitting in his store.
        task.ladderID = "assignment"
        context.insert(task)
        try context.save()

        let result = Reconcile.run(in: context)

        #expect(task.ladderID == "Assignment / Test")
        #expect(result.laddersRenamed == 1)
    }

    @MainActor
    @Test("A ladder he built himself is left alone - it has no id to confuse it with")
    func customLaddersAreUntouched() throws {
        let context = try emptyStore()
        let task = TaskItem(title: "Custom")
        task.reminderMinutes = [90, 30]
        task.ladderID = "Lab report"
        context.insert(task)
        try context.save()

        let result = Reconcile.run(in: context)

        #expect(task.ladderID == "Lab report")
        #expect(result.laddersRenamed == 0)
    }

    @MainActor
    @Test("Editing reminders keeps the name form, not the id")
    func editingRemindersKeepsTheName() throws {
        let context = try emptyStore()
        let task = TaskItem(title: "Edited")
        context.insert(task)
        task.apply(Ladder.quiz)
        #expect(task.ladderID == "Quiz")

        // Re-assigning the same offsets re-derives the ladder; it must not flip
        // back to the id form, which is what broke the checkmark.
        task.triggers = Ladder.quiz.triggers
        #expect(task.ladderID == "Quiz")
    }

}
