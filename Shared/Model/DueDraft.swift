import Foundation

/// Everything a deadline is, before it belongs to a task.
///
/// The add sheet has no `TaskItem` yet - it is building one - and the detail
/// view has one already. A picker written against `TaskItem` therefore could
/// not serve both, which is how the app ended up with a proper picker on the
/// detail screen and a bare month grid on the add sheet. This is the shape
/// both of them can edit.
struct DueDraft: Equatable {
    var date: Date?
    var isAllDay = false
    /// The ladder's display NAME, which is the canonical form of `ladderID`.
    /// A ladder he built himself has no id, so the name is the only thing both
    /// kinds can be identified by.
    var ladderID: String?
    /// Carried alongside the name so `apply` needs no store lookup - a draft is
    /// a plain struct and has no context to look anything up in.
    var ladderMinutes: [Int] = []
    var repeatRule: RepeatRule = .never
    var awaitsSchedule = false
    var scheduleAskDays = 7

    /// The instant the task is actually filed at. An all-day task still needs
    /// one to hang its reminders off, and 23:59 is what "that day" means for
    /// anything you have to hand in.
    func resolvedDate(in zone: TimeZone = .current) -> Date? {
        guard let date else { return nil }
        guard isAllDay else { return date }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return cal.date(bySettingHour: 23, minute: 59, second: 0, of: date) ?? date
    }

    var ladder: Ladder? { Ladder.named(ladderID) }

    /// What the chosen ladder will actually fire at, whether it is one of the
    /// five or one he made.
    var summary: String {
        Set(ladderMinutes.filter { $0 >= 0 }).sorted(by: >)
            .map { Trigger(minutesBefore: $0).shortLabel }
            .joined(separator: " · ")
    }

    static func from(_ task: TaskItem) -> DueDraft {
        DueDraft(date: task.dueDate,
                 isAllDay: task.isAllDay,
                 ladderID: task.ladderID,
                 ladderMinutes: task.reminderMinutes,
                 repeatRule: task.repeatRule,
                 awaitsSchedule: task.awaitsSchedule,
                 scheduleAskDays: task.scheduleAskDays)
    }

    /// `includingReminders` is false when the full `ReminderEditor` and
    /// `RepeatEditor` were on screen: those write to the task as you go, so
    /// applying the draft's copy afterwards would throw away a custom ladder
    /// the moment Done was pressed.
    func apply(to task: TaskItem, includingReminders: Bool = true) {
        task.dueDate = resolvedDate(in: task.timeZone)
        task.isAllDay = isAllDay
        task.awaitsSchedule = awaitsSchedule
        task.scheduleAskDays = max(1, scheduleAskDays)
        if awaitsSchedule, date == nil, task.scheduleAskedAt == nil {
            task.scheduleAskedAt = .now
        }
        if includingReminders {
            task.repeatRule = repeatRule
            // Set together, in this order: assigning triggers re-derives
            // ladderID from the offsets, which would drop a custom ladder's
            // name on the floor.
            task.reminderMinutes = Set(ladderMinutes.filter { $0 >= 0 }).sorted(by: >)
            task.ladderID = task.reminderMinutes.isEmpty ? nil : ladderID
        }
        // Setting a real time answers the question the app was going to ask,
        // so it stops asking.
        if !isAllDay, date != nil { task.awaitsSchedule = false }
        if !task.awaitsSchedule { task.scheduleAskedAt = nil }
    }
}

