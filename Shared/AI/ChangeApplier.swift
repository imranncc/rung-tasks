import Foundation
import SwiftData

/// Writes approved changes into the store. Everything the assistant proposes
/// funnels through here, so there is exactly one place where a proposal becomes
/// a real deadline.
@MainActor
public enum ChangeApplier {

    /// Applies `changes` in dependency order and returns how many landed.
    /// Structure comes first so a task can reference a list or course created in
    /// the same batch.
    @discardableResult
    public static func apply(_ changes: [AssistChange],
                             in context: ModelContext,
                             zone: TimeZone = .current) -> Int {
        var applied = 0

        var boards = fetch(Board.self, context)
        var tags = fetch(Tag.self, context)
        var ladders = fetch(LadderPreset.self, context)
        var tasks = fetch(TaskItem.self, context)

        // Pass 1: lists, courses, ladders.
        for change in changes where !change.isTask {
            switch change.kind {
            case .createList:
                guard let name = change.title?.trimmed, !name.isEmpty,
                      !boards.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame })
                else { continue }
                let board = Board(name: name, symbol: "list.bullet",
                                  colorHex: colour(for: name),
                                  sortIndex: (boards.map(\.sortIndex).max() ?? 0) + 1)
                context.insert(board); boards.append(board); applied += 1

            case .createCourse:
                guard let name = change.title?.trimmed, !name.isEmpty,
                      !tags.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame })
                else { continue }
                let tag = Tag(name: name, colorHex: colour(for: name),
                              sortIndex: (tags.map(\.sortIndex).max() ?? 0) + 1)
                context.insert(tag); tags.append(tag); applied += 1

            case .createLadder:
                guard let name = change.title?.trimmed, !name.isEmpty,
                      let mins = change.minutes, !mins.isEmpty,
                      !ladders.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame })
                else { continue }
                guard mins.allSatisfy({ $0 >= 0 }) else { continue }
                let preset = LadderPreset(name: name, minutes: Array(Set(mins)),
                                          sortIndex: (ladders.map(\.sortIndex).max() ?? 0) + 1)
                context.insert(preset); ladders.append(preset); applied += 1

            default:
                break
            }
        }

        // Pass 2: the tasks themselves.
        for change in changes where change.isTask {
            if change.kind != .deleteTask, change.due != nil,
               change.dueDate(zone: zone) == nil { continue }
            if change.kind != .deleteTask, (change.reminders ?? []).isEmpty, let name = change.ladder {
                let matches = ladders.filter { $0.name.caseInsensitiveCompare(name) == .orderedSame }
                guard matches.count == 1 else { continue }
            }
            if change.kind != .deleteTask, let minutes = change.reminders, minutes.contains(where: { $0 < 0 }) { continue }
            if change.kind != .deleteTask, let raw = change.repeatRule, RepeatRule.parse(raw) == nil { continue }
            switch change.kind {
            case .createTask:
                guard let title = change.title?.trimmed, !title.isEmpty else { continue }
                let task = TaskItem(title: title, dueDate: change.dueDate(zone: zone))
                configure(task, from: change, boards: boards, tags: &tags,
                          ladders: ladders, context: context, zone: zone)
                context.insert(task); tasks.append(task); applied += 1

            case .updateTask:
                guard let task = find(change.match, in: tasks) else { continue }
                if let title = change.title?.trimmed, !title.isEmpty { task.title = title }
                if change.due != nil, let due = change.dueDate(zone: zone) { task.dueDate = due }
                configure(task, from: change, boards: boards, tags: &tags,
                          ladders: ladders, context: context, zone: zone)
                task.modifiedAt = .now
                applied += 1

            case .deleteTask:
                guard let task = find(change.match, in: tasks),
                      let name = change.match?.trimmed,
                      task.title.caseInsensitiveCompare(name) == .orderedSame else { continue }
                context.delete(task)
                tasks.removeAll { $0.persistentModelID == task.persistentModelID }
                applied += 1

            default:
                break
            }
        }

        try? context.save()
        return applied
    }

    // MARK: Pieces

    /// Applies every field the change actually carries, and leaves the rest
    /// alone - so an update that only moves a date doesn't quietly wipe notes.
    private static func configure(_ task: TaskItem,
                                  from change: AssistChange,
                                  boards: [Board],
                                  tags: inout [Tag],
                                  ladders: [LadderPreset],
                                  context: ModelContext,
                                  zone: TimeZone) {
        if let notes = change.notes, !notes.isEmpty { task.notes = notes }
        if let allDay = change.allDay { task.isAllDay = allDay }
        if let priority = change.priority { task.priority = priority }
        if let raw = change.repeatRule, let rule = RepeatRule.parse(raw) { task.repeatRule = rule }
        if change.kind == .createTask || change.due != nil { task.timeZoneID = zone.identifier }

        if let name = change.list?.trimmed,
           let board = boards.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            task.board = board
        } else if change.kind == .createTask && task.board == nil {
            task.board = boards.first(where: \.isInbox) ?? boards.first
        }

        if let name = change.course?.trimmed, !name.isEmpty {
            let tag = tags.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
                ?? {
                    // The model asked for a course it didn't stage a create for.
                    // Making it is better than silently dropping the filing.
                    let new = Tag(name: name, colorHex: colour(for: name),
                                  sortIndex: (tags.map(\.sortIndex).max() ?? 0) + 1)
                    context.insert(new); tags.append(new)
                    return new
                }()
            if !(task.tags ?? []).contains(where: { $0.persistentModelID == tag.persistentModelID }) {
                task.tags = (task.tags ?? []) + [tag]
            }
        }

        // Explicit minutes win over a named ladder: that's how the model handles
        // a deadline none of the standing ladders suits.
        if let mins = change.reminders, !mins.isEmpty {
            task.triggers = Array(Set(mins)).map(Trigger.init(minutesBefore:))
        } else if let name = change.ladder,
                  let preset = ladders.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            task.apply(preset)
        }
    }

    /// Exact title first, then case-insensitive, then a unique prefix. The model
    /// is told to copy titles verbatim, but a stray trailing space shouldn't
    /// cost the user the change.
    private static func find(_ title: String?, in tasks: [TaskItem]) -> TaskItem? {
        guard let needle = title?.trimmed, !needle.isEmpty else { return nil }
        let exact = tasks.filter { $0.title == needle }
        if !exact.isEmpty { return exact.count == 1 ? exact[0] : nil }
        let loose = tasks.filter { $0.title.caseInsensitiveCompare(needle) == .orderedSame }
        if !loose.isEmpty { return loose.count == 1 ? loose[0] : nil }
        let prefixed = tasks.filter { $0.title.lowercased().hasPrefix(needle.lowercased()) }
        return prefixed.count == 1 ? prefixed[0] : nil
    }

    private static func fetch<T: PersistentModel>(_ type: T.Type, _ context: ModelContext) -> [T] {
        (try? context.fetch(FetchDescriptor<T>())) ?? []
    }

    /// Stable colour per name, so the same course keeps its dot between runs.
    private static func colour(for name: String) -> String {
        let hash = abs(name.lowercased().unicodeScalars.reduce(5381) { ($0 &* 33) &+ Int($1.value) })
        return Palette.colors[hash % Palette.colors.count]
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
