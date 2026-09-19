import Foundation
import SwiftData

/// A task list. Called `Board` rather than `List` to stay clear of SwiftUI.List.
@Model
public final class Board {
    public var name: String = ""
    public var symbol: String = "tray"
    public var colorHex: String = "#8E99A4"
    public var sortIndex: Int = 0
    public var isInbox: Bool = false

    @Relationship(deleteRule: .cascade, inverse: \TaskItem.board)
    public var tasks: [TaskItem]? = []

    public init(name: String, symbol: String = "tray", colorHex: String = "#8E99A4",
                sortIndex: Int = 0, isInbox: Bool = false) {
        self.name = name
        self.symbol = symbol
        self.colorHex = colorHex
        self.sortIndex = sortIndex
        self.isInbox = isInbox
    }
}

/// A course tag. Colour matches the dot TickTick draws in the sidebar.
@Model
public final class Tag {
    public var name: String = ""
    public var colorHex: String = "#8E99A4"
    public var sortIndex: Int = 0

    /// CloudKit requires every relationship to have an inverse. Without this
    /// one the whole schema fails validation, the container falls back to a
    /// local store, and nothing ever syncs.
    public var tasks: [TaskItem]? = []

    public init(name: String, colorHex: String = "#8E99A4", sortIndex: Int = 0) {
        self.name = name
        self.colorHex = colorHex
        self.sortIndex = sortIndex
    }
}

@Model
public final class TaskItem {
    /// Stable across devices and CloudKit syncs; keys the notification requests.
    public var uid: String = UUID().uuidString
    public var title: String = ""
    public var notes: String = ""

    /// Absolute instant the task is due. Rendered in `timeZoneID`.
    public var dueDate: Date?
    public var isAllDay: Bool = false
    /// IANA identifier, e.g. "America/Toronto". Kept explicitly so a task keeps
    /// its intended wall-clock time across travel, matching TickTick.
    public var timeZoneID: String = TimeZone.current.identifier

    /// Reminder offsets stored as raw minutes-before, so SwiftData/CloudKit only
    /// ever sees primitives. Sorted furthest-out first on write.
    public var reminderMinutes: [Int] = []

    /// Which ladder was applied, if any. Nil once the user hand-edits away from one.
    public var ladderID: String?

    // MARK: Waiting on a date or a time

    /// The course has not announced when this happens yet.
    ///
    /// A deadline the outline prints as "Not stated" is not the same thing as a
    /// deadline at 23:59 - and a progress meeting with no date at all is not the
    /// same as one that is simply far away. Both used to be stored as if the
    /// missing piece were known, which is how a real appointment quietly becomes
    /// a task nobody ever scheduled. When this is set the app chases the gap:
    /// with a due date it asks `scheduleAskDays` beforehand, and with no due date
    /// it asks every `scheduleAskDays` until one exists.
    public var awaitsSchedule: Bool = false

    /// Days before the due date to ask - or, with no due date, the interval
    /// between repeats of the question. 7 suits a course that posts times about
    /// a week ahead.
    public var scheduleAskDays: Int = 7

    /// When the question was last put. Keeps a weekly chase weekly rather than
    /// letting every launch re-ask it.
    public var scheduleAskedAt: Date?

    /// Recurrence, stored as RepeatRule.raw. See RepeatRule.
    public var repeatRaw: String = "never"

    public var priority: Int = 0          // 0 none · 1 low · 3 medium · 5 high
    public var isCompleted: Bool = false
    public var completedAt: Date?
    public var createdAt: Date = Date()
    public var modifiedAt: Date = Date()
    public var sortIndex: Int = 0

    public var board: Board?
    @Relationship(inverse: \Tag.tasks)
    public var tags: [Tag]? = []

    public init(title: String, dueDate: Date? = nil, board: Board? = nil) {
        self.title = title
        self.dueDate = dueDate
        self.board = board
    }

    // MARK: Derived

    public var triggers: [Trigger] {
        get { reminderMinutes.map(Trigger.init(minutesBefore:)).sorted() }
        set {
            reminderMinutes = Array(Set(newValue.map(\.minutesBefore))).sorted(by: >)
            // The NAME, not the id. A custom ladder has no id, so the name is
            // the only form both kinds can share - and it is what the pickers
            // compare against and the detail view prints.
            ladderID = Ladder.matching(triggers)?.name
            modifiedAt = .now
        }
    }

    /// No per-task cap. iOS's 64-pending-notification limit is a budget across
    /// ALL tasks, which NotificationScheduler handles with a rolling window, so
    /// capping any single task was arbitrary. Stack as many as the deadline warrants.

    public var timeZone: TimeZone { TimeZone(identifier: timeZoneID) ?? .current }

    /// True when the row should read as a day rather than a moment. Driven by
    /// the flag, not by guessing from a 23:59 due date - a real 23:59 deadline
    /// and a date with no time are different things and used to look identical.
    public var showsClock: Bool { dueDate != nil && !isAllDay }

    /// What is actually missing, for the question the notification asks.
    public enum Missing: String, Sendable { case date, time, nothing }

    public var missingPiece: Missing {
        guard awaitsSchedule else { return .nothing }
        if dueDate == nil { return .date }
        return isAllDay ? .time : .nothing
    }

    /// The next moment to ask about the gap, or nil when nothing is missing.
    ///
    /// With a due date the question comes `scheduleAskDays` before it, at 9am,
    /// because a time you are chasing is only useful while there is still room
    /// to chase it. With no due date there is nothing to count back from, so it
    /// repeats on the same cadence from whenever it was last asked.
    public func nextScheduleAsk(now: Date = .now) -> Date? {
        guard awaitsSchedule, missingPiece != .nothing, !isCompleted else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let days = max(1, scheduleAskDays)

        if let due = dueDate {
            guard let ask = cal.date(byAdding: .day, value: -days, to: due),
                  let at9 = cal.date(bySettingHour: 9, minute: 0, second: 0, of: ask)
            else { return nil }
            // Already inside the window: ask today instead of never.
            if at9 <= now {
                guard due > now, let today = cal.date(bySettingHour: 9, minute: 0, second: 0, of: now)
                else { return nil }
                let next = today > now ? today : cal.date(byAdding: .day, value: 1, to: today)
                guard let next, next < due else { return nil }
                return next
            }
            return at9
        }

        let from = scheduleAskedAt ?? now
        guard let next = cal.date(byAdding: .day, value: days, to: from),
              let at9 = cal.date(bySettingHour: 9, minute: 0, second: 0, of: next) else { return nil }
        if at9 > now { return at9 }
        let elapsed = cal.dateComponents([.day], from: cal.startOfDay(for: at9),
                                         to: cal.startOfDay(for: now)).day ?? 0
        let last = elapsed - elapsed % days
        if let today = cal.date(byAdding: .day, value: last, to: at9), today > now { return today }
        guard last <= Int.max - days else { return nil }
        return cal.date(byAdding: .day, value: last + days, to: at9)
    }

    public func apply(_ ladder: Ladder) {
        triggers = ladder.triggers
        ladderID = ladder.name
    }

    public func apply(_ preset: LadderPreset) {
        triggers = preset.triggers
        ladderID = preset.name
    }

    /// Every reminder instant still in the future.
    public func pendingFireDates(after now: Date = .now) -> [(Trigger, Date)] {
        guard let dueDate, !isCompleted else { return [] }
        return triggers
            .map { ($0, $0.fireDate(due: dueDate)) }
            .filter { $0.1 > now }
    }

    public var repeatRule: RepeatRule {
        get { RepeatRule(raw: repeatRaw) }
        set { repeatRaw = newValue.raw; modifiedAt = .now }
    }

    /// Completing a repeating task rolls it forward instead of retiring it.
    /// Returns true when it recurred rather than completed.
    @discardableResult
    public func completeOrRecur() -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard repeatRule.isRepeating, let due = dueDate,
              let next = repeatRule.next(after: due, calendar: calendar), next > due else {
            isCompleted = true
            completedAt = .now
            return false
        }
        isCompleted = false
        completedAt = nil
        dueDate = next
        modifiedAt = .now
        return true
    }

    /// Reminder summary as the date popover shows it.
    public var reminderSummary: String {
        triggers.isEmpty ? "None" : triggers.map(\.label).joined(separator: ", ")
    }
}
