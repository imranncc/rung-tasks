import Foundation
import SwiftData

/// Collapsing the second copy of everything that a second device created.
///
/// ## How the duplicates happen
///
/// A fresh install has an empty store, so it seeds its lists and ladders. But
/// the store is empty at that moment only because CloudKit has not finished its
/// first import - the account already had them. Both sets then sync, and the
/// sidebar shows Inbox twice forever. CloudKit-backed stores cannot carry a
/// unique constraint, so nothing stops it at the database level.
///
/// `Reconcile` is the repair: group by name, keep one, move everything that
/// pointed at the losers, delete the rest. `SeedData` waiting for the first
/// import is the prevention; this stays because a repair is still needed for
/// the accounts that already diverged, and because any future race lands here.
///
/// ## Picking the survivor
///
/// Two devices running this at once must not each delete the other's survivor.
/// The winner is therefore chosen by a rule both devices compute identically
/// from replicated data rather than by whichever row happens to be first
/// locally: the copy carrying the most tasks, and only then the lowest
/// `signature`. Seeded duplicates are byte-identical, so signature alone left
/// the choice to local fetch order - and if two devices chose differently they
/// would delete each other's survivor and the list would vanish. Counting tasks
/// first makes the copy people actually use the one that lives, and because
/// every loser's tasks are reassigned before it goes, nothing is orphaned even
/// in the race.
public enum Reconcile {

    public struct Result: Codable, Sendable, Equatable {
        public var boardsMerged = 0
        public var tagsMerged = 0
        public var laddersMerged = 0
        public var tasksMoved = 0
        public var tasksMerged = 0
        public var laddersRenamed = 0
        public var summary: String {
            "merged \(boardsMerged) list(s), \(tagsMerged) tag(s), \(laddersMerged) ladder(s), "
            + "\(tasksMerged) task(s); moved \(tasksMoved) task(s); "
            + "renamed \(laddersRenamed) ladder reference(s)"
        }
        public var isEmpty: Bool {
            boardsMerged == 0 && tagsMerged == 0 && laddersMerged == 0 && tasksMerged == 0
                && laddersRenamed == 0
        }
    }

    /// Case- and whitespace-insensitive, because "school" and "School " are the
    /// same list to the person looking at the sidebar.
    static func key(_ name: String) -> String {
        name.lowercased()
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    @discardableResult
    public static func run(in context: ModelContext) -> Result {
        var result = Result()

        // MARK: Ladder references
        //
        // `ladderID` used to be written two ways - the id from
        // `apply(_ ladder:)` and the display name from `apply(_ preset:)` and
        // the importer - so the same ladder read as two different things and a
        // task lost its checkmark the moment its reminders were edited. The
        // name is canonical now; this rewrites the id form in place. Cheap, and
        // it only ever touches a value that is already one of the five.
        for task in (try? context.fetch(FetchDescriptor<TaskItem>())) ?? [] {
            guard let current = task.ladderID,
                  let ladder = Ladder.all.first(where: {
                      $0.id.caseInsensitiveCompare(current) == .orderedSame
                  }),
                  ladder.name != current else { continue }
            task.ladderID = ladder.name
            result.laddersRenamed += 1
        }

        // MARK: Lists
        let boards = (try? context.fetch(FetchDescriptor<Board>())) ?? []
        for (_, group) in Dictionary(grouping: boards, by: { key($0.name) }) where group.count > 1 {
            let ordered = group.sorted { a, b in
                let ca = (a.tasks ?? []).count, cb = (b.tasks ?? []).count
                return ca == cb ? signature(a) < signature(b) : ca > cb
            }
            guard let keeper = ordered.first else { continue }
            for loser in ordered.dropFirst() {
                for task in loser.tasks ?? [] {
                    task.board = keeper
                    result.tasksMoved += 1
                }
                loser.tasks = []
                context.delete(loser)
                result.boardsMerged += 1
            }
            // An account with two Inboxes only needs one to answer to the name.
            keeper.isInbox = group.contains(where: \.isInbox)
        }

        // MARK: Course tags
        let tags = (try? context.fetch(FetchDescriptor<Tag>())) ?? []
        for (_, group) in Dictionary(grouping: tags, by: { key($0.name) }) where group.count > 1 {
            let ordered = group.sorted { a, b in
                let ca = (a.tasks ?? []).count, cb = (b.tasks ?? []).count
                return ca == cb ? signature(a) < signature(b) : ca > cb
            }
            guard let keeper = ordered.first else { continue }
            for loser in ordered.dropFirst() {
                for task in loser.tasks ?? [] {
                    var list = (task.tags ?? []).filter { $0 !== loser }
                    if !list.contains(where: { $0 === keeper }) { list.append(keeper) }
                    task.tags = list
                }
                loser.tasks = []
                context.delete(loser)
                result.tagsMerged += 1
            }
        }

        // MARK: Ladders
        // Tasks hold a ladder by name, not by reference, so nothing needs
        // repointing - the extra rows just clutter the picker.
        let ladders = (try? context.fetch(FetchDescriptor<LadderPreset>())) ?? []
        for (_, group) in Dictionary(grouping: ladders, by: { key($0.name) }) where group.count > 1 {
            let ordered = group.sorted { signature($0) < signature($1) }
            for loser in ordered.dropFirst() {
                context.delete(loser)
                result.laddersMerged += 1
            }
        }

        // MARK: The tasks themselves
        //
        // Until now this collapsed duplicate lists and tags but left duplicate
        // TASKS alone, which is the pair anyone actually reads: the sidebar
        // said Inbox once and the list under it said "Submit Team Charter"
        // twice. Same cause as the rest - two devices writing either side of a
        // first CloudKit import - so the same repair applies.
        result.tasksMerged += mergeTasks(in: context)

        if !result.isEmpty { try? context.save() }
        return result
    }

    /// A task is the same task as another when a person could not tell them
    /// apart: same title, same due date, same list, both still open.
    ///
    /// Deliberately not title alone. "Weekly reading" twice in a term is two
    /// pieces of work; "Weekly reading" twice on the same day in the same list
    /// is one piece of work that synced badly. Completed tasks are left alone
    /// entirely - a record of having done something twice is not a duplicate,
    /// and merging history is not this function's business.
    private static func mergeTasks(in context: ModelContext) -> Int {
        let tasks = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
        guard !tasks.isEmpty else { return 0 }

        // Reserve all repeated IDs before matching by appearance. A finished
        // occurrence can't tell us whether another device reopened the task.
        let repeated = Dictionary(grouping: tasks, by: \.uid)
            .values.filter { $0.count > 1 }
        let byUid = Set(repeated.flatMap { $0 }.map(\.uid))
        var groups = repeated.filter { rows in
            rows.allSatisfy { !$0.isCompleted && $0.completedAt == nil }
        }
        groups += Dictionary(grouping: tasks.filter {
            !$0.isCompleted && $0.completedAt == nil && !byUid.contains($0.uid)
        },
                             by: { duplicateKey($0) })
            .values.filter { $0.count > 1 }

        let doomed = groups.reduce(0) { $0 + $1.count - 1 }
        guard doomed > 0 else { return 0 }

        // The floor under an automatic delete.
        //
        // This runs unattended on every launch, against a store that is the
        // only copy of a term's deadlines. If a future change to the key ever
        // made unrelated tasks look alike - a nil date reading as one value,
        // say, or a title normaliser gone wrong - the honest failure is to do
        // nothing and say so, not to quietly empty the list. A real duplicate
        // problem is a handful of rows; a quarter of the store is a bug.
        let ceiling = max(5, tasks.count / 4)
        guard doomed <= ceiling else {
            print("[reconcile] refusing to merge \(doomed) of \(tasks.count) task(s): "
                + "that is not duplication, that is a bug. Nothing was deleted.")
            return 0
        }

        var merged = 0
        for group in groups { merged += collapse(group, in: context) }
        return merged
    }

    private struct DuplicateKey: Hashable {
        let title: String
        let due: Date?
        let board: String?
    }

    private static func duplicateKey(_ task: TaskItem) -> DuplicateKey {
        DuplicateKey(title: key(task.title), due: task.dueDate, board: task.board.map { key($0.name) })
    }

    /// Keeps the copy that carries the most, then the oldest, then the lowest
    /// uid - a rule two devices running this at the same moment both compute
    /// from replicated data, so neither deletes the other's survivor.
    private static func collapse(_ group: [TaskItem], in context: ModelContext) -> Int {
        let ordered = group.sorted { a, b in
            let ra = a.triggers.count, rb = b.triggers.count
            if ra != rb { return ra > rb }
            let na = a.notes.count, nb = b.notes.count
            if na != nb { return na > nb }
            if a.createdAt != b.createdAt { return a.createdAt < b.createdAt }
            return a.uid < b.uid
        }
        guard let keeper = ordered.first else { return 0 }
        var removed = 0
        for loser in ordered.dropFirst() {
            // Tags the loser carried and the keeper did not are still true of
            // the task, so they move across rather than going with the row.
            var list = keeper.tags ?? []
            for tag in loser.tags ?? [] where !list.contains(where: { $0 === tag }) {
                list.append(tag)
            }
            keeper.tags = list
            loser.tags = []
            context.delete(loser)
            removed += 1
        }
        return removed
    }

    // MARK: The tie-break

    private static func signature(_ b: Board) -> String {
        "\(b.sortIndex)|\(b.symbol)|\(b.colorHex)|\(b.isInbox ? 0 : 1)"
    }
    private static func signature(_ t: Tag) -> String {
        "\(t.sortIndex)|\(t.colorHex)"
    }
    private static func signature(_ l: LadderPreset) -> String {
        "\(l.sortIndex)|\(l.isBuiltIn ? 0 : 1)|\(l.minutes.map(String.init).joined(separator: ","))"
    }
}
