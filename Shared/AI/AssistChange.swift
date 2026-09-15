import Foundation

/// One change the assistant wants to make. It never writes to the store itself:
/// it stages these, they render as cards you tick through, and only what is
/// still selected when you hit Apply is written. A wrong due date in a deadline
/// app is the one mistake you can't recover from, so approval stays explicit.
public struct AssistChange: Codable, Identifiable, Hashable, Sendable {

    public enum Kind: String, Codable, Sendable {
        case createTask  = "create_task"
        case updateTask  = "update_task"
        case deleteTask  = "delete_task"
        case createList  = "create_list"
        case createCourse = "create_course"
        case createLadder = "create_ladder"
    }

    public var id = UUID()
    /// Short handle the assistant uses to point at this row while it's still on
    /// screen - "c1", "c2". Assigned when staged; never set by the model.
    public var ref = ""
    public var kind: Kind

    /// Free-text key the model uses to link related changes - normally a course
    /// code. Cards section on it, so a 14-item syllabus reads as one course
    /// rather than fourteen unrelated rows.
    public var group: String?

    /// Exact title of the existing task, for update and delete.
    public var match: String?

    public var title: String?
    public var notes: String?

    /// "2026-09-25T23:59", in the user's own time zone.
    public var due: String?
    public var allDay: Bool?

    public var list: String?     // Board
    public var course: String?   // Tag
    public var ladder: String?

    /// Explicit minutes-before-due. Wins over `ladder` when both are present,
    /// which is how the model handles a deadline no standing ladder fits.
    public var reminders: [Int]?

    /// RepeatRule.raw - "weekly", "every:2:week", and so on.
    public var repeatRule: String?

    public var priority: Int?

    /// One line in the model's own words: what this is, and why it thinks so.
    /// Where it's guessing, this is where it says so.
    public var why: String?

    /// Ladder definition, used only by `createLadder`.
    public var minutes: [Int]?

    enum CodingKeys: String, CodingKey {
        case kind, group, match, title, notes, due
        case allDay = "all_day"
        case list, course, ladder, reminders
        case repeatRule = "repeat"
        case priority, why, minutes
    }

    public init(kind: Kind, group: String? = nil, match: String? = nil, title: String? = nil,
                notes: String? = nil, due: String? = nil, allDay: Bool? = nil,
                list: String? = nil, course: String? = nil, ladder: String? = nil,
                reminders: [Int]? = nil, repeatRule: String? = nil, priority: Int? = nil,
                why: String? = nil, minutes: [Int]? = nil) {
        self.kind = kind; self.group = group; self.match = match; self.title = title
        self.notes = notes; self.due = due; self.allDay = allDay
        self.list = list; self.course = course; self.ladder = ladder
        self.reminders = reminders; self.repeatRule = repeatRule; self.priority = priority
        self.why = why; self.minutes = minutes
    }

    // MARK: Derived

    /// Local-time parser. The model is told to emit wall-clock time with no zone
    /// offset, because "due 23:59" means 23:59 where the student is sitting.
    public static func date(from string: String?, zone: TimeZone = .current) -> Date? {
        guard let string, !string.isEmpty else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = zone
        for format in ["yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd HH:mm", "yyyy-MM-dd"] {
            f.dateFormat = format
            if let d = f.date(from: string) {
                // A bare date means end of day, matching how a syllabus reads.
                if format == "yyyy-MM-dd" {
                    var cal = Calendar.current; cal.timeZone = zone
                    return cal.date(bySettingHour: 23, minute: 59, second: 0, of: d) ?? d
                }
                return d
            }
        }
        return nil
    }

    public func dueDate(zone: TimeZone = .current) -> Date? { Self.date(from: due, zone: zone) }

    public var repeatValue: RepeatRule { RepeatRule(raw: repeatRule) }

    /// What the row is called, before any store lookup.
    public var subject: String { title ?? match ?? "Untitled" }

    public var symbol: String {
        switch kind {
        case .createTask:   "plus.circle.fill"
        case .updateTask:   "pencil.circle.fill"
        case .deleteTask:   "minus.circle.fill"
        case .createList:   "tray.fill"
        case .createCourse: "tag.fill"
        case .createLadder: "bell.badge.fill"
        }
    }

    public var verb: String {
        switch kind {
        case .createTask:   "Add"
        case .updateTask:   "Change"
        case .deleteTask:   "Delete"
        case .createList:   "New list"
        case .createCourse: "New course"
        case .createLadder: "New ladder"
        }
    }

    /// Whether this row carries scheduling worth drawing chips for.
    public var isTask: Bool {
        kind == .createTask || kind == .updateTask || kind == .deleteTask
    }
}

public extension AssistChange {
    /// Applies only the fields actually present, and reports what moved.
    ///
    /// Partial on purpose: when he says "give Test 1 more reminders", correcting
    /// the reminders must not quietly blank the notes or the date alongside them.
    mutating func amend(with input: [String: Any]) -> [String] {
        var touched: [String] = []
        if let v = input["title"] as? String { title = v; touched.append("title") }
        if let v = input["notes"] as? String { notes = v; touched.append("notes") }
        if let v = input["due"] as? String { due = v; touched.append("date") }
        if let v = input["all_day"] as? Bool { allDay = v; touched.append("all-day") }
        if let v = input["list"] as? String { list = v; touched.append("list") }
        if let v = input["course"] as? String { course = v; touched.append("course") }
        if let v = input["ladder"] as? String {
            // Explicit offsets outrank a named ladder, so they have to get out of
            // the way - otherwise the ladder he just asked for does nothing.
            ladder = v
            reminders = nil
            touched.append("ladder")
        }
        if let v = input["reminders"] as? [Int], !v.isEmpty {
            reminders = v
            touched.append("reminders")
        }
        if let v = input["repeat"] as? String { repeatRule = v; touched.append("repeat") }
        if let v = input["priority"] as? Int { priority = v; touched.append("priority") }
        // The reason line is bookkeeping, not a change he asked for.
        if let v = input["why"] as? String { why = v }
        return touched
    }
}

/// Resolves a change's reminders into concrete offsets, whether the model named
/// a ladder or listed the minutes itself.
public enum ReminderResolver {
    public static func minutes(for change: AssistChange, ladders: [String: [Int]]) -> [Int] {
        if let explicit = change.reminders, !explicit.isEmpty {
            return Array(Set(explicit)).sorted(by: >)
        }
        if let name = change.ladder, let mins = ladders[name] {
            return mins.sorted(by: >)
        }
        return []
    }
}
