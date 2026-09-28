import Foundation
import UserNotifications
import WidgetKit
import SwiftData

/// Keeps the system's pending-notification queue in sync with the task store.
///
/// ## Why this class is not trivial
///
/// iOS holds a hard maximum of **64 pending local notifications per app**. Once
/// you're over, `UNUserNotificationCenter` silently drops the furthest-out ones -
/// no error, no callback. For a five-reminder ladder that's about 12 fully
/// laddered tasks of runway, which is exactly the kind of limit you discover in
/// week six when a reminder doesn't arrive.
///
/// The fix is to treat the queue as a *rolling window*: only ever schedule the
/// chronologically-nearest `budget` reminders, and re-fill as they fire.
///
@MainActor
public final class NotificationScheduler {

    public static let shared = NotificationScheduler()
    private init() {}

    /// Kept under iOS's 64 so hand-placed requests (snoozes, test pings) can't
    /// push a real reminder out of the queue.
    public nonisolated static let budget = 60

    private let center = UNUserNotificationCenter.current()
    private nonisolated static let separator = "~"

    // MARK: Authorisation

    @discardableResult
    public func requestAuthorization() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    public func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    // MARK: The refresh

    /// Recomputes the window and reconciles it with what's already pending.
    /// Cheap enough to call liberally - it diffs rather than tearing down.
    public func refresh(context: ModelContext, now: Date = .now) async {
        guard let open = try? fetchOpenTasks(context: context) else { return }
        let desired = Self.window(from: open, now: now)
        let desiredByID = Dictionary(uniqueKeysWithValues: desired.map { ($0.identifier, $0) })

        let pending = await center.pendingNotificationRequests()
        let pendingIDs = Set(pending.map(\.identifier))
        let desiredIDs = Set(desiredByID.keys)

        // Drop anything that is no longer wanted, or whose fire date moved, or
        // whose wording has since changed.
        //
        // The wording half was missing, and it is not a small omission: a
        // request already sitting in the system queue keeps whatever text it
        // was built with. Rewriting how a reminder reads changed nothing for
        // the sixty already scheduled, and a renamed task went on announcing
        // its old name until its date happened to move. Comparing the text is
        // what makes an edit to a task, or to this file, actually arrive.
        var stale = pendingIDs.subtracting(desiredIDs)
        for request in pending {
            guard let wanted = desiredByID[request.identifier] else { continue }
            let movedInTime = (request.trigger as? UNCalendarNotificationTrigger)?
                .nextTriggerDate()
                .map { abs($0.timeIntervalSince(wanted.fireDate)) > 1 } ?? true
            let reworded = request.content.title != wanted.title
                        || request.content.body != wanted.body
            if movedInTime || reworded || Self.isOldWording(request.content) {
                stale.insert(request.identifier)
            }
        }
        if !stale.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: Array(stale))
        }

        let toAdd = desired.filter { !pendingIDs.contains($0.identifier) || stale.contains($0.identifier) }
        for item in toAdd {
            do { try await center.add(item.makeRequest()) }
            catch { /* a single failed add must not abort the rest */ }
        }

        // The widget reads the same store but does not observe it - without this
        // it keeps showing whatever it last rendered, which is why a changed due
        // date never appeared. refresh() runs after every mutation, so this is
        // the one place that has to remember.
        // Already on the lock screen, still saying it the old way. These can
        // only be removed, never corrected, but leaving them is worse: they are
        // the copy actually being read.
        //
        // And the ones about a task that is finished. Ticking a task off only
        // ever cancelled what was still pending, so every reminder that had
        // already gone off stayed in Notification Center after the task was
        // done - the lock screen kept nagging about work that was handed in.
        // TickTick clears them on completion; so does this, on every refresh,
        // which also catches a completion that arrived from the other device.
        let delivered = await center.deliveredNotifications()
        let openByUID = Dictionary(open.map { ($0.uid, $0) }, uniquingKeysWith: { a, _ in a })
        let outdated = delivered
            .filter { Self.isOldWording($0.request.content)
                   || Self.isFinished($0.request, delivered: $0.date, open: openByUID) }
            .map(\.request.identifier)
        if !outdated.isEmpty {
            center.removeDeliveredNotifications(withIdentifiers: outdated)
        }

        WidgetCenter.shared.reloadAllTimelines()
    }

    /// True when a delivered notification is about something no longer owed:
    /// the task is completed or deleted, or it has moved on to a later
    /// occurrence (a repeat rolled forward, or the date pushed back) so the
    /// reminder describes a deadline that no longer exists.
    nonisolated static func isFinished(_ request: UNNotificationRequest,
                                       delivered: Date,
                                       open: [String: TaskItem]) -> Bool {
        let uid = (request.content.userInfo["uid"] as? String)
            ?? request.identifier.components(separatedBy: separator).first
            ?? request.identifier
        guard let task = open[uid] else { return true }
        // A question has no due-date window to fall out of.
        if request.identifier.hasSuffix("\(separator)ask") { return task.missingPiece == .nothing }
        guard let due = task.dueDate else { return true }
        if let suffix = request.identifier.components(separatedBy: separator).last,
           let minute = Int(suffix), !task.reminderMinutes.contains(minute) { return true }
        // Earlier than the first rung of the current deadline could fire, with
        // a minute of slack for delivery jitter.
        let first = task.triggers.map { $0.fireDate(due: due) }.min() ?? due
        return delivered < min(first, due).addingTimeInterval(-60)
    }

    nonisolated private static func isOldWording(_ content: UNNotificationContent) -> Bool {
        (content.userInfo[wordingKey] as? Int ?? 0) < wordingVersion
    }

    /// Prints the queue the system is really holding, with the category and
    /// buttons attached to each request. Used to check the questions by looking
    /// at them rather than by trusting the code that built them.
    public func dumpPending() async {
        let pending = await center.pendingNotificationRequests()
        let categories = await center.notificationCategories()
        print("[pending] \(pending.count) request(s); \(categories.count) categor(ies) registered")
        for category in categories {
            print("[pending] category \(category.identifier): "
                  + category.actions.map { "\($0.identifier)=\($0.title)" }.joined(separator: ", "))
        }
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm"
        for request in pending.sorted(by: { ($0.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()
            ?? .distantFuture < ($1.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() ?? .distantFuture }) {
            let when = (request.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()
            print("[pending] \(when.map(f.string(from:)) ?? "?")  "
                  + "\(request.content.categoryIdentifier.isEmpty ? "-" : request.content.categoryIdentifier)  "
                  + "\(request.identifier)  \(request.content.title) | \(request.content.body)")
        }
    }

    /// Wipes everything this app scheduled. Used on sign-out / store reset.
    public func removeAll() {
        center.removeAllPendingNotificationRequests()
    }

    // MARK: Window computation (pure, and therefore testable)

    /// Bumped whenever the wording changes.
    ///
    /// A notification's text is fixed when it is SCHEDULED, not when it is
    /// shown, and one already delivered cannot be rewritten at all. So after a
    /// reword the old sentences keep arriving from the queue, and the ones
    /// already on the lock screen sit there indefinitely. Stamping each request
    /// with the wording it was built from makes both cases detectable: anything
    /// carrying an older stamp is torn down and rebuilt, delivered ones
    /// included.
    public nonisolated static let wordingVersion = 2
    private nonisolated static let wordingKey = "fmt"

    enum Kind: Equatable { case reminder, question }

    struct Item: Equatable {
        let identifier: String
        let title: String
        let body: String
        let fireDate: Date
        let isFinalCall: Bool
        var kind: Kind = .reminder

        func makeRequest() -> UNNotificationRequest {
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            // Every deadline reminder is time-sensitive, which is what puts the
            // TIME SENSITIVE label on it and lets it through a Focus. TickTick
            // does the same. The cost is that an early rung of a ladder
            // interrupts as readily as the last one, so a five-rung ladder is
            // five interruptions - worth knowing before adding more rungs.
            content.interruptionLevel = .timeSensitive
            content.threadIdentifier = identifier
                .components(separatedBy: NotificationScheduler.separator).first ?? identifier

            // A question is not a deadline going off. It gets its own buttons
            // and never pierces Focus - being asked at 9am whether a time has
            // been announced is not worth waking anyone.
            if kind == .question {
                content.categoryIdentifier = NotificationScheduler.questionCategory
                content.interruptionLevel = .active
                content.sound = nil
            }
            content.userInfo[NotificationScheduler.wordingKey] =
                NotificationScheduler.wordingVersion
            content.userInfo["uid"] = identifier
                .components(separatedBy: NotificationScheduler.separator).first ?? identifier

            // Preserve the absolute deadline across travel and repeated local hours.
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(secondsFromGMT: 0)!
            let parts = calendar.dateComponents(
                [.calendar, .timeZone, .year, .month, .day, .hour, .minute, .second], from: fireDate)
            return UNNotificationRequest(
                identifier: identifier,
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
        }
    }

    /// The nearest `budget` reminders across all open tasks, soonest first.
    nonisolated static func window(from tasks: [TaskItem],
                                   now: Date = .now,
                                   budget: Int = NotificationScheduler.budget) -> [Item] {
        guard budget > 0 else { return [] }
        // A second instance with the same UID cannot safely receive an action.
        let groups = Dictionary(grouping: tasks, by: \.uid)
        let eligible = groups.values.compactMap { rows -> TaskItem? in
            guard let row = rows.first, !row.uid.isEmpty, !row.uid.contains(separator),
                  rows.allSatisfy({ $0 === row }) else { return nil }
            return row
        }
        var all: [Item] = []
        for task in eligible where !task.isCompleted {
            guard let due = task.dueDate else { continue }
            let triggers = task.triggers
            let nearest = triggers.last?.minutesBefore
            for trigger in triggers {
                let fire = trigger.fireDate(due: due)
                guard fire > now else { continue }
                all.append(Item(
                    identifier: "\(task.uid)\(separator)\(trigger.minutesBefore)",
                    title: Self.displayTitle(for: task),
                    // Relative to when it FIRES, not to now. A reminder built today and
                    // delivered tomorrow morning would otherwise arrive saying
                    // "Tomorrow" about something due that same afternoon.
                    body: Self.body(due: due, allDay: task.isAllDay,
                                    timeZone: task.timeZone, now: fire),
                    fireDate: fire,
                    isFinalCall: trigger.minutesBefore == nearest))
            }
        }
        // Questions compete for the same 64 slots as reminders, so they go
        // through the same nearest-first window rather than a reserve of their
        // own. There are only ever a handful.
        for task in eligible where task.awaitsSchedule {
            guard let ask = task.nextScheduleAsk(now: now), ask > now else { continue }
            all.append(Item(
                identifier: "\(task.uid)\(separator)ask",
                title: Self.displayTitle(for: task),
                body: Self.question(for: task),
                fireDate: ask,
                isFinalCall: false,
                kind: .question))
        }

        var seen = Set<String>()
        let ordered = all.sorted {
            if $0.fireDate == $1.fireDate { return $0.identifier < $1.identifier }
            return $0.fireDate < $1.fireDate
        }
        return Array(ordered.filter { seen.insert($0.identifier).inserted }.prefix(budget))
    }

    /// Asked in the words of whatever is actually missing.
    nonisolated static func question(for task: TaskItem) -> String {
        switch task.missingPiece {
        case .time:
            let f = DateFormatter()
            f.timeZone = task.timeZone
            f.dateFormat = "EEEE d MMMM"
            let day = task.dueDate.map(f.string(from:)) ?? "the day"
            return "Has a time been set for \(day) yet?"
        case .date:
            return "Still no date for this. Has it been announced?"
        case .nothing:
            return ""
        }
    }

    /// When the thing is due, and nothing else.
    ///
    /// The old line was "Due in 2 days - Sun 20 Sep, 11:59 PM": it said the
    /// same fact twice, in two units, and spent the width doing it. TickTick
    /// writes the task on one line and the date on the next - "Tomorrow",
    /// "Today, 3:00 PM" - and that is the whole notification. The lead time is
    /// already obvious from the fact that your phone just went off.
    ///
    /// Formats come from the locale rather than a fixed pattern, so 24-hour
    /// clocks and day-first regions get their own spelling instead of mine.
    nonisolated static func body(due: Date,
                                 allDay: Bool,
                                 timeZone: TimeZone,
                                 now: Date = .now) -> String {
        let day = dayWord(due: due, timeZone: timeZone, now: now)
        guard !allDay else { return day }
        return "\(day), \(clock(due, timeZone))"
    }

    /// How many days out, counted against `now`.
    ///
    /// Counted rather than asked with isDateInToday: that consults the system
    /// clock, so a reminder built today for delivery tomorrow morning would be
    /// worded from today's point of view and arrive saying "Tomorrow" about
    /// something due that same afternoon.
    nonisolated static func dayOffset(due: Date, timeZone: TimeZone, now: Date) -> Int {
        var cal = Calendar.current
        cal.timeZone = timeZone
        return cal.dateComponents([.day],
                                  from: cal.startOfDay(for: now),
                                  to: cal.startOfDay(for: due)).day ?? 0
    }

    /// The day on its own, in the wording every surface shares.
    ///
    /// `abbreviated` drops the weekday, for places too narrow to carry it.
    nonisolated static func dayWord(due: Date, timeZone: TimeZone,
                                    now: Date, abbreviated: Bool = false) -> String {
        switch dayOffset(due: due, timeZone: timeZone, now: now) {
        case  0: return "Today"
        case  1: return "Tomorrow"
        case -1: return "Yesterday"
        default:
            var cal = Calendar.current
            cal.timeZone = timeZone
            let f = DateFormatter()
            f.timeZone = timeZone
            let sameYear = cal.isDate(due, equalTo: now, toGranularity: .year)
            if abbreviated {
                f.setLocalizedDateFormatFromTemplate(sameYear ? "dMMM" : "dMMMyy")
            } else {
                f.setLocalizedDateFormatFromTemplate(sameYear ? "EEEdMMM" : "EEEdMMMyyyy")
            }
            return f.string(from: due)
        }
    }

    /// The same fact, narrowed for a widget row.
    ///
    /// A widget row is a title and a date competing for one line, and the date
    /// wins every tie because it is laid out last. "Fri, Sep 25, 11:59 PM" took
    /// half the row and said nothing the day alone did not - nobody plans next
    /// Friday to the minute. So the clock appears only where it changes what
    /// you would do now, today and tomorrow, and the weekday is dropped once
    /// the date is far enough out that the number is what you are reading.
    nonisolated static func shortWhen(due: Date, allDay: Bool,
                                      timeZone: TimeZone, now: Date = .now) -> String {
        let day = dayWord(due: due, timeZone: timeZone, now: now, abbreviated: true)
        let near = (0...1).contains(dayOffset(due: due, timeZone: timeZone, now: now))
        guard near, !allDay else { return day }
        return "\(day) \(clock(due, timeZone))"
    }

    nonisolated private static func clock(_ due: Date, _ timeZone: TimeZone) -> String {
        let t = DateFormatter()
        t.timeZone = timeZone
        t.setLocalizedDateFormatFromTemplate("jmm")
        return t.string(from: due)
    }

    /// The title as it should be read, anywhere it is read.
    ///
    nonisolated static func displayTitle(for task: TaskItem) -> String {
        plainDashes(task.title)
    }

    /// The title split into the course it is filed under and the work itself.
    ///
    /// Only for places too narrow to hold both on one line. The small widget is
    /// 158pt wide, and with the course restored every row there read
    /// "ASTROLAB 5P..." - three rows of truncated course code and not one word
    /// of what was actually due. Splitting lets the task have the wide line and
    /// the course ride along with the date underneath, so nothing is lost.
    ///
    /// Matched against the task's own course and list names rather than guessed
    /// at with a pattern, so a title that merely contains a dash - "Read
    /// chapters 8 - 9" - is left whole.
    nonisolated static func split(for task: TaskItem) -> (course: String?, work: String) {
        let title = plainDashes(task.title)
        let owners = (task.tags ?? []).map(\.name) + [task.board?.name].compactMap { $0 }
        for owner in owners where !owner.isEmpty {
            for separator in [" - ", ": "] {
                let prefix = owner + separator
                guard title.hasPrefix(prefix) else { continue }
                let work = String(title.dropFirst(prefix.count))
                    .trimmingCharacters(in: .whitespaces)
                // A title that is nothing but its course keeps the course:
                // an empty row says less than a redundant one.
                return work.isEmpty ? (nil, title) : (owner, work)
            }
        }
        return (nil, title)
    }

    /// En dash, em dash, minus sign and the horizontal bar all become "-".
    nonisolated static func plainDashes(_ text: String) -> String {
        var out = text
        for dash in ["\u{2014}", "\u{2013}", "\u{2212}", "\u{2015}"] {
            out = out.replacingOccurrences(of: dash, with: "-")
        }
        return out
    }

    // MARK: Fetch

    /// Undated tasks used to be filtered out here, which is exactly why a thing
    /// waiting for a date could never be chased: it had no date, so it was never
    /// looked at. Anything awaiting scheduling is included whether or not it has
    /// one yet.
    private func fetchOpenTasks(context: ModelContext) throws -> [TaskItem] {
        try Self.readEligible(in: context)
    }

    nonisolated static func readEligible(in context: ModelContext) throws -> [TaskItem] {
        let descriptor = FetchDescriptor<TaskItem>()
        let tasks = try context.fetch(descriptor)
        let grouped = Dictionary(grouping: tasks, by: \.uid)
        return tasks.filter {
            grouped[$0.uid]?.count == 1 && !$0.isCompleted && ($0.dueDate != nil || $0.awaitsSchedule)
        }
    }

    // MARK: Questions

    public nonisolated static let questionCategory = "RUNG_ASK_SCHEDULE"
    public nonisolated static let setAction = "RUNG_SET_SCHEDULE"
    public nonisolated static let laterAction = "RUNG_ASK_LATER"

    /// Registered once at launch. Without the category the two buttons simply
    /// do not appear and the notification becomes a dead end.
    public func registerCategories() {
        let set = UNNotificationAction(identifier: Self.setAction,
                                       title: "Set time", options: [.foreground])
        let later = UNNotificationAction(identifier: Self.laterAction,
                                         title: "Ask me again in a week", options: [])
        let category = UNNotificationCategory(identifier: Self.questionCategory,
                                              actions: [set, later],
                                              intentIdentifiers: [],
                                              options: [])
        center.setNotificationCategories([category])
    }

    nonisolated static func questionTarget(_ uid: String, in rows: [TaskItem]) -> TaskItem? {
        let matches = rows.filter { $0.uid == uid }
        guard !uid.isEmpty, matches.count == 1, let task = matches.first,
              !task.isCompleted, task.missingPiece != .nothing else { return nil }
        return task
    }

    /// "Ask me again in a week" only means anything if the clock restarts, so
    /// the answer is recorded on the task and the window recomputed.
    public func postpone(uid: String, context: ModelContext, now: Date = .now) async {
        let all = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
        guard let task = Self.questionTarget(uid, in: all) else { return }
        task.scheduleAskedAt = now
        // A dated task counts back from its due date, so postponing it has to
        // shorten the lead instead - otherwise the same moment is chosen again.
        if let due = task.dueDate {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = task.timeZone
            let daysLeft = cal.dateComponents([.day], from: now, to: due).day ?? 0
            task.scheduleAskDays = max(1, min(task.scheduleAskDays, daysLeft - 7))
        }
        task.modifiedAt = .now
        try? context.save()
        await refresh(context: context, now: now)
    }
}
