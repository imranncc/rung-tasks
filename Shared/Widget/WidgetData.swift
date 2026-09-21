import Foundation
import SwiftData
import WidgetKit

/// Reading the store the way the widget reads it.
///
/// Kept out of the extension so the app can build the same entry and render it
/// for inspection. A widget you cannot look at without a home screen is a
/// widget that gets debugged by guessing.
public enum WidgetData {
    public static func load(limit: Int,
                            options: WidgetOptions = WidgetOptions(),
                            now: Date = .now) -> Entry {
        guard let container = try? RungStore.container() else {
            return Entry(date: now, items: [], total: 0, options: options)
        }
        let context = ModelContext(container)
        // Every dated task, completed or not, then filtered here: a #Predicate
        // cannot express "outstanding, or finished in the last hour" against an
        // optional date, and the widget's store is small enough that it need
        // not try.
        let descriptor = FetchDescriptor<TaskItem>(
            predicate: #Predicate { $0.dueDate != nil },
            sortBy: [SortDescriptor(\.dueDate, order: .forward)])
        let dated = (try? context.fetch(descriptor)) ?? []

        return project(dated, limit: limit, options: options, now: now)
    }

    static func project(_ tasks: [TaskItem], limit: Int, options: WidgetOptions, now: Date) -> Entry {
        let dated = ListRules.ordered(tasks.filter { $0.dueDate != nil })
        let inScope = dated.filter { scope(options.scope, holds: $0, now: now) }
        let cutoff = now.addingTimeInterval(-WidgetAction.completedGrace)
        let candidates = inScope.filter { task in
            guard task.isCompleted else { return true }
            guard options.showCompleted else { return false }
            return (task.completedAt ?? .distantPast) > cutoff
        }

        // Open rows first, then take the limit. Taking the limit first let a
        // ticked row hold a slot that belonged to something still owed. Entry
        // still does the final ordering - see Entry.init.
        let groups = Dictionary(grouping: tasks, by: \.uid)
        let visible = candidates.filter { !$0.uid.isEmpty && groups[$0.uid]?.count == 1 }
        let ranked = visible.filter { !$0.isCompleted } + visible.filter(\.isCompleted)
        let items = ranked.prefix(max(0, limit)).map { task in
            let parts = NotificationScheduler.split(for: task)
            return Entry.Item(
                id: task.uid,
                title: NotificationScheduler.displayTitle(for: task),
                course: parts.course,
                due: task.dueDate ?? now,
                allDay: task.isAllDay,
                done: task.isCompleted)
        }
        // `total` counts what is still outstanding in this list, not what is
        // drawn: the number beside the header is the size of the list, the way
        // TickTick's is, and a row you just ticked should make it go down.
        // When the first ticked row on screen is due to leave, so the timeline
        // can carry an entry for that instant rather than hoping a reload
        // arrives on time. WidgetKit treats a reload date as a hint and can be
        // hours late; an entry already in the timeline is drawn when it is due.
        let shown = Set(items.map(\.id))
        let clearsAt = visible
            .filter { $0.isCompleted && shown.contains($0.uid) }
            .compactMap(\.completedAt)
            .min()
            .map { $0.addingTimeInterval(WidgetAction.completedGrace) }
        return Entry(date: now,
                     items: Array(items),
                     total: inScope.filter { !$0.isCompleted }.count,
                     options: options,
                     clearsAt: clearsAt)
    }

    /// The same windows the app's own sidebar uses, so a widget set to Today
    /// and the app's Today agree on what today means - overdue included, since
    /// filtering to strictly today is how the thing you have already missed
    /// becomes the thing nothing ever shows you.
    private static func scope(_ scope: WidgetScope, holds task: TaskItem, now: Date) -> Bool {
        guard let due = task.dueDate else { return false }
        let cal = Calendar.current
        switch scope {
        case .upcoming:
            return true
        case .today, .next7:
            return due < ListRules.cutoff(daysAhead: scope == .today ? 0 : 7,
                                          now: now, calendar: cal)
        case .inbox:
            return task.board?.isInbox ?? true
        }
    }
}

extension WidgetData {
    static func timeline(starting initial: Entry, load: (Date) -> Entry) -> [Entry] {
        var result = [initial]
        while let last = result.last, let next = last.clearsAt, next > last.date,
              result.count <= 16 {
            let updated = load(next)
            guard updated.date >= next else { break }
            result.append(updated)
        }
        return result
    }
}
