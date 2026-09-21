import Foundation
import SwiftData

/// Loading a term of real deadlines from a file instead of typing them in.
///
/// ## Why this exists
///
/// A semester's deliverables arrive as a course outline, not as taps. Entering
/// thirty of them by hand is an hour of work and one transposed date away from a
/// missed deadline. This reads them from a small JSON file and writes them
/// through the normal `ModelContext`, which is the part that matters: writing
/// into the SQLite file directly would never reach CloudKit, because the
/// mirroring delegate only sees changes made through Core Data.
///
/// ## Running it twice
///
/// Matching is by title, normalised. A second run of the same file updates the
/// rows it made the first time rather than duplicating them, so a corrected
/// outline is a re-run, not a cleanup job. Anything the file does not mention is
/// left alone - this never deletes.

// MARK: - The file format

public struct ImportEntry: Codable, Sendable, Equatable {
    /// The only required field.
    public var title: String
    public var notes: String?
    /// Course tag. Created, with a colour, if it does not exist yet.
    public var course: String?
    /// List name. Defaults to School when a course is given, Inbox otherwise.
    public var board: String?
    /// "2026-10-14 22:00", or "2026-10-14" for a whole day (filed at 23:59).
    /// Omitted entirely for a task with no deadline.
    public var due: String?
    /// IANA identifier. Defaults to `ImportOptions.defaultTimeZone`.
    public var timeZone: String?
    /// A ladder name or id: "Assignment / Test", "quiz", "Reflection"…
    public var ladder: String?
    /// Explicit minutes-before. Wins over `ladder` when both are given.
    public var reminders: [Int]?
    /// 0 none · 1 low · 3 medium · 5 high.
    public var priority: Int?
    /// A day rather than a moment. Inferred when `due` carries no time, so it
    /// is only worth stating to force a dated-time entry to read as a whole day.
    public var allDay: Bool?
    /// "weekly", "every 2 weeks", "weekdays"... A repeating task rolls its own
    /// date forward when it is completed, which is how a lecture or a weekly
    /// lab is one row instead of twelve.
    public var repeatRule: String?
    /// The course has not announced the date or the time yet - have the app ask.
    public var awaitsSchedule: Bool?
    /// Days before the due date to ask, or the interval when there is no date.
    public var askDays: Int?

    /// `repeat` is a Swift keyword, so the property is `repeatRule` and this
    /// maps it back to the word anyone would actually write in the file.
    enum CodingKeys: String, CodingKey {
        case title, notes, course, board, due, timeZone, ladder, reminders
        case priority, allDay, awaitsSchedule, askDays
        case repeatRule = "repeat"
    }

    public init(title: String, notes: String? = nil, course: String? = nil,
                board: String? = nil, due: String? = nil, timeZone: String? = nil,
                ladder: String? = nil, reminders: [Int]? = nil, priority: Int? = nil,
                allDay: Bool? = nil, awaitsSchedule: Bool? = nil, askDays: Int? = nil,
                repeatRule: String? = nil) {
        self.title = title; self.notes = notes; self.course = course
        self.board = board; self.due = due; self.timeZone = timeZone
        self.ladder = ladder; self.reminders = reminders; self.priority = priority
        self.allDay = allDay; self.awaitsSchedule = awaitsSchedule; self.askDays = askDays
        self.repeatRule = repeatRule
    }
}

/// A course group, so a colour scheme can be stated in one place rather than
/// being whatever `Palette.next` happened to hand out first.
///
/// A group listed here needs no tasks at all. That is the point: a course that
/// has announced nothing yet still gets its name and its colour, so the sidebar
/// is the term rather than the part of the term that has deadlines.
public struct ImportGroup: Codable, Sendable, Equatable {
    /// Matched case-insensitively against groups that already exist.
    public var name: String
    /// "#RRGGBB". Omit to leave an existing group's colour alone, or to let a
    /// new one take the next free colour from the palette.
    public var color: String?

    public init(name: String, color: String? = nil) {
        self.name = name; self.color = color
    }
}

public struct ImportFile: Codable, Sendable {
    /// Free text, for your own benefit when you open the file next September.
    public var label: String?
    public var defaultTimeZone: String?
    public var defaultBoard: String?
    /// Groups to create or recolour before any task is filed.
    public var groups: [ImportGroup]?
    public var tasks: [ImportEntry]

    public init(label: String? = nil, defaultTimeZone: String? = nil,
                defaultBoard: String? = nil, groups: [ImportGroup]? = nil,
                tasks: [ImportEntry]) {
        self.label = label; self.defaultTimeZone = defaultTimeZone
        self.defaultBoard = defaultBoard; self.groups = groups
        self.tasks = tasks
    }
}

// MARK: - What happened

public struct ImportReport: Codable, Sendable, Equatable {
    public struct Row: Codable, Sendable, Equatable {
        public var title: String
        public var action: String      // created · updated · unchanged · rejected
        public var due: String?
        public var reminders: [Int]
        public var detail: String?
    }
    public struct GroupRow: Codable, Sendable, Equatable {
        public var name: String
        public var action: String   // created · recoloured · unchanged
        public var color: String?
    }
    public var rows: [Row] = []
    public var groups: [GroupRow] = []
    public var problems: [String] = []
    public var dryRun = false

    public var created: Int   { rows.filter { $0.action == "created" }.count }
    public var updated: Int   { rows.filter { $0.action == "updated" }.count }
    public var unchanged: Int { rows.filter { $0.action == "unchanged" }.count }
    public var rejected: Int  { rows.filter { $0.action == "rejected" }.count }

    public var summary: String {
        let head = dryRun ? "DRY RUN" : "APPLIED"
        let touched = groups.filter { $0.action != "unchanged" }.count
        let groupPart = touched == 0 ? "" : ", \(touched) group(s) set"
        return "\(head): \(created) created, \(updated) updated, "
             + "\(unchanged) unchanged, \(rejected) rejected\(groupPart), "
             + "\(problems.count) problems"
    }

    /// One line per task, aligned, so a thirty-row import can be read at a glance.
    public var table: String {
        let w = rows.map(\.title.count).max() ?? 0
        let groupLines = groups.map { g in
            "\(g.action.padded(12))\(g.name)   \(g.color ?? "")"
        }
        let taskLines = rows.map { r in
            let pad = String(repeating: " ", count: max(0, w - r.title.count))
            let when = r.due ?? "no date"
            let bells = r.reminders.isEmpty ? "-" : r.reminders.map(Trigger.init(minutesBefore:))
                .sorted().map(\.shortLabel).joined(separator: "·")
            let why = r.detail.map { "  (\($0))" } ?? ""
            return "\(r.action.padded(9))\(r.title)\(pad)   \(when.padded(17))\(bells)\(why)"
        }
        return (groupLines + taskLines).joined(separator: "\n")
    }
}

private extension String {
    func padded(_ n: Int) -> String {
        count >= n ? self + " " : self + String(repeating: " ", count: n - count)
    }
}

// MARK: - The importer

public enum TaskImporter {

    public static let defaultTimeZone = "America/Toronto"

    public enum Failure: Error, CustomStringConvertible {
        case unreadable(String)
        case malformed(String)
        public var description: String {
            switch self {
            case .unreadable(let s): "could not read \(s)"
            case .malformed(let s):  "not a valid import file: \(s)"
            }
        }
    }

    public static func load(_ url: URL) throws -> ImportFile {
        guard let data = try? Data(contentsOf: url) else {
            throw Failure.unreadable(url.path)
        }
        do { return try JSONDecoder().decode(ImportFile.self, from: data) }
        catch { throw Failure.malformed(String(describing: error)) }
    }

    /// Titles are the join key, so they are compared the way a person would:
    /// case and surrounding or repeated whitespace do not make two rows different.
    /// "#1B7355", "1b7355" and " #1b7355 " are the same colour; anything else
    /// is refused rather than stored as a string the picker cannot render.
    static func normaliseHex(_ raw: String) -> String? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, s.allSatisfy(\.isHexDigit) else { return nil }
        return "#" + s.uppercased()
    }

    public static func normalise(_ title: String) -> String {
        title.lowercased()
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    /// Built in the task's own time zone from calendar components, never by
    /// adding seconds to a reference date: America/Toronto loses an hour on
    /// 1 November, and "23:59" has to stay 23:59 on both sides of it.
    static func parseDue(_ text: String, zone: TimeZone) -> (date: Date, allDay: Bool)? {
        let input = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard input.wholeMatch(of: /[0-9]{4}-[0-9]{2}-[0-9]{2}( [0-9]{2}:[0-9]{2})?/) != nil else { return nil }
        let parts = input.split(separator: " ", maxSplits: 1).map(String.init)
        let ymd = parts[0].split(separator: "-").compactMap { Int($0) }
        guard ymd.count == 3 else { return nil }

        var hour = 23, minute = 59, allDay = true
        if parts.count == 2 {
            let hm = parts[1].split(separator: ":").compactMap { Int($0) }
            guard hm.count == 2 else { return nil }
            (hour, minute, allDay) = (hm[0], hm[1], false)
        }
        guard (1...12).contains(ymd[1]), (1...31).contains(ymd[2]),
              (0...23).contains(hour), (0...59).contains(minute) else { return nil }

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        var c = DateComponents()
        c.year = ymd[0]; c.month = ymd[1]; c.day = ymd[2]
        c.hour = hour; c.minute = minute; c.second = 0
        // `date(from:)` returns a date for 31 February; asking for the components
        // back is what catches it.
        guard let date = cal.date(from: c) else { return nil }
        let back = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        guard back.year == ymd[0], back.month == ymd[1], back.day == ymd[2],
              back.hour == hour, back.minute == minute else { return nil }
        return (date, allDay)
    }

    // MARK: Apply

    public static func apply(_ file: ImportFile,
                             in context: ModelContext,
                             dryRun: Bool) -> ImportReport {
        var report = ImportReport()
        report.dryRun = dryRun

        let zoneName = file.defaultTimeZone ?? defaultTimeZone
        guard let fileZone = TimeZone(identifier: zoneName) else {
            report.problems.append("unknown time zone '\(zoneName)' for the whole file; nothing applied")
            return report
        }

        var seen = Set<String>()
        for entry in file.tasks {
            let key = normalise(entry.title)
            if key.isEmpty {
                report.problems.append("an entry has a blank title; skipped")
                continue
            }
            if !seen.insert(key).inserted {
                report.problems.append("'\(entry.title)' appears twice in the file; only the first was used")
                continue
            }
        }

        let existing = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
        let matches = Dictionary(grouping: existing) { normalise($0.title) }
        let byTitle = matches.compactMapValues { $0.count == 1 ? $0.first : nil }

        let boards = (try? context.fetch(FetchDescriptor<Board>())) ?? []
        var tags = (try? context.fetch(FetchDescriptor<Tag>())) ?? []
        let presets = (try? context.fetch(FetchDescriptor<LadderPreset>())) ?? []

        // Groups first, so a task's course lands on a group that already has
        // the colour it was told to have rather than one Palette.next guessed
        // at a moment earlier.
        for wanted in file.groups ?? [] {
            let name = wanted.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if name.isEmpty {
                report.problems.append("a group entry has a blank name; skipped")
                continue
            }

            var hex: String?
            if let raw = wanted.color {
                guard let ok = normaliseHex(raw) else {
                    report.problems.append("group '\(name)': '\(raw)' is not a #RRGGBB colour; left alone")
                    continue
                }
                hex = ok
            }

            if let found = tags.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
                if let hex, found.colorHex.caseInsensitiveCompare(hex) != .orderedSame {
                    if !dryRun { found.colorHex = hex }
                    report.groups.append(.init(name: found.name, action: "recoloured", color: hex))
                } else {
                    report.groups.append(.init(name: found.name, action: "unchanged", color: found.colorHex))
                }
            } else {
                let colour = hex ?? Palette.next(after: tags.map(\.colorHex))
                if !dryRun {
                    let made = Tag(name: name, colorHex: colour, sortIndex: tags.count)
                    context.insert(made)
                    tags.append(made)
                }
                report.groups.append(.init(name: name, action: "created", color: colour))
            }
        }

        var applied = Set<String>()
        for entry in file.tasks {
            let key = normalise(entry.title)
            guard !key.isEmpty, applied.insert(key).inserted else { continue }

            if (matches[key]?.count ?? 0) > 1 {
                report.rows.append(.init(title: entry.title, action: "rejected", due: entry.due,
                                         reminders: [], detail: "multiple matching tasks"))
                continue
            }
            guard let zone = TimeZone(identifier: entry.timeZone ?? zoneName) else {
                report.rows.append(.init(title: entry.title, action: "rejected", due: entry.due,
                                         reminders: [], detail: "unknown task time zone"))
                continue
            }

            // A deadline that does not parse must not quietly become an undated
            // task - that is the failure that loses a submission.
            var due: Date?
            var allDay = false
            if let text = entry.due {
                guard let parsed = parseDue(text, zone: zone) else {
                    report.rows.append(.init(title: entry.title, action: "rejected",
                                             due: text, reminders: [],
                                             detail: "unreadable date"))
                    continue
                }
                due = parsed.date; allDay = parsed.allDay
            }

            var minutes: [Int] = []
            var ladderName: String?
            if let explicit = entry.reminders {
                minutes = Array(Set(explicit.filter { $0 >= 0 })).sorted(by: >)
                if minutes.count != Set(explicit).count {
                    report.problems.append("'\(entry.title)': negative reminder offsets dropped")
                }
            } else if let wanted = entry.ladder {
                if let preset = presets.first(where: {
                    $0.name.caseInsensitiveCompare(wanted) == .orderedSame
                }) ?? presets.first(where: {
                    Ladder.named(wanted.lowercased())?.name == $0.name
                }) {
                    minutes = preset.minutes
                    ladderName = preset.name
                } else {
                    report.problems.append("'\(entry.title)': no ladder called '\(wanted)'; left with no reminders")
                }
            }
            if due == nil && !minutes.isEmpty && !(entry.awaitsSchedule ?? false) {
                report.problems.append("'\(entry.title)': reminders need a due date; they were dropped")
                minutes = []
                ladderName = nil
            }

            let wantedBoard = entry.board ?? file.defaultBoard
                ?? (entry.course != nil ? "School" : nil)
            let board = boards.first { $0.name.caseInsensitiveCompare(wantedBoard ?? "") == .orderedSame }
                ?? boards.first(where: \.isInbox)
            if let wantedBoard, !boards.contains(where: { $0.name.caseInsensitiveCompare(wantedBoard) == .orderedSame }) {
                report.problems.append("'\(entry.title)': no list called '\(wantedBoard)'; filed in \(board?.name ?? "Inbox")")
            }

            // A repeat that cannot be read is refused outright, for the same
            // reason a bad date is: a lecture quietly filed as a one-off is a
            // row that stops existing after its first week.
            var repeats = RepeatRule.never
            if let wanted = entry.repeatRule {
                guard let parsed = RepeatRule.parse(wanted) else {
                    report.rows.append(.init(title: entry.title, action: "rejected",
                                             due: nil, reminders: [],
                                             detail: "cannot read the repeat '\(wanted)'"))
                    continue
                }
                repeats = parsed
            }

            var tag: Tag?
            if let course = entry.course, !course.isEmpty {
                if let found = tags.first(where: { $0.name.caseInsensitiveCompare(course) == .orderedSame }) {
                    tag = found
                } else if dryRun {
                    tag = Tag(name: course)
                } else {
                    let made = Tag(name: course,
                                   colorHex: Palette.next(after: tags.map(\.colorHex)),
                                   sortIndex: tags.count)
                    context.insert(made)
                    tags.append(made)
                    tag = made
                }
            }

            let dueText = due.map { iso($0, zone: zone, allDay: allDay) }

            if let task = byTitle[key] {
                let priorBoard = task.board?.name
                let before = fingerprint(task)
                if !dryRun { write(entry, into: task, due: due, allDay: allDay, zone: zone,
                                   minutes: minutes, ladder: ladderName, board: board, tag: tag,
                                   repeats: repeats) }
                let changed = dryRun ? willChange(entry, task, due, allDay, zone,
                                                  minutes, ladderName, board, tag, repeats)
                                     : before != fingerprint(task)
                let moved = board.map { $0.name != priorBoard } ?? false
                var note = moved
                    ? "moving to \(board?.name ?? "?") from \(priorBoard ?? "no list")"
                    : (changed ? "matched an existing task" : nil)
                if repeats.isRepeating {
                    note = [note, repeats.label.lowercased()].compactMap { $0 }.joined(separator: ", ")
                }
                report.rows.append(.init(title: entry.title,
                                         action: changed ? "updated" : "unchanged",
                                         due: dueText, reminders: minutes,
                                         detail: note))
            } else {
                if !dryRun {
                    let task = TaskItem(title: entry.title.trimmingCharacters(in: .whitespacesAndNewlines),
                                        dueDate: due, board: board)
                    context.insert(task)
                    write(entry, into: task, due: due, allDay: allDay, zone: zone,
                          minutes: minutes, ladder: ladderName, board: board, tag: tag,
                          repeats: repeats)
                }
                report.rows.append(.init(title: entry.title, action: "created",
                                         due: dueText, reminders: minutes,
                                         detail: repeats.isRepeating ? repeats.label.lowercased() : nil))
            }
        }

        if !dryRun { try? context.save() }
        return report
    }

    // MARK: Pieces

    private static func write(_ entry: ImportEntry, into task: TaskItem,
                              due: Date?, allDay: Bool, zone: TimeZone,
                              minutes: [Int], ladder: String?,
                              board: Board?, tag: Tag?,
                              repeats: RepeatRule = .never) {
        task.title = entry.title.trimmingCharacters(in: .whitespacesAndNewlines)
        task.dueDate = due
        task.isAllDay = allDay
        task.timeZoneID = zone.identifier
        task.reminderMinutes = minutes.sorted(by: >)
        task.ladderID = ladder
        task.repeatRule = repeats
        task.priority = entry.priority ?? task.priority
        task.isAllDay = entry.allDay ?? allDay
        task.awaitsSchedule = entry.awaitsSchedule ?? false
        if let days = entry.askDays { task.scheduleAskDays = max(1, days) }
        // With no due date there is nothing to count back from, so the chase is
        // anchored here instead. Without it the first question lands a week
        // after whenever the scheduler next happens to run, which is not a
        // moment anyone chose.
        if task.awaitsSchedule, due == nil, task.scheduleAskedAt == nil {
            task.scheduleAskedAt = .now
        }
        if let notes = entry.notes { task.notes = notes }
        if let board { task.board = board }
        if let tag, !(task.tags ?? []).contains(where: { $0.name == tag.name }) {
            task.tags = (task.tags ?? []) + [tag]
        }
        task.modifiedAt = .now
    }

    /// Everything the importer is allowed to write, so a real run can tell
    /// whether it actually changed anything. The list and the tags were both
    /// missing, so moving a whole term between lists reported "unchanged".
    private static func fingerprint(_ t: TaskItem) -> String {
        let tags = (t.tags ?? []).map { $0.name }.sorted().joined(separator: ",")
        var parts: [String] = []
        parts.append(t.title)
        parts.append(String(t.dueDate?.timeIntervalSince1970 ?? -1))
        parts.append(t.reminderMinutes.map(String.init).joined(separator: "."))
        parts.append(String(t.priority))
        parts.append(t.notes)
        parts.append(t.timeZoneID)
        parts.append(t.board?.name ?? "-")
        parts.append(String(t.isAllDay))
        parts.append(String(t.awaitsSchedule))
        parts.append(String(t.scheduleAskDays))
        parts.append(t.repeatRaw)
        parts.append(t.ladderID ?? "")
        parts.append(tags)
        return parts.joined(separator: "|")
    }

    /// A dry run is only worth running if it tells the truth about everything
    /// the real run would touch. The list and the course tag were both left out,
    /// so moving a whole term from one list to another reported "unchanged" for
    /// every row - the one thing you would have wanted it to say.
    private static func willChange(_ e: ImportEntry, _ t: TaskItem, _ due: Date?,
                                   _ allDay: Bool, _ zone: TimeZone,
                                   _ minutes: [Int], _ ladder: String?,
                                   _ board: Board?, _ tag: Tag?,
                                   _ repeats: RepeatRule = .never) -> Bool {
        t.title != e.title.trimmingCharacters(in: .whitespacesAndNewlines)
            || t.dueDate != due
            || t.isAllDay != (e.allDay ?? allDay)
            || t.awaitsSchedule != (e.awaitsSchedule ?? false)
            || (e.askDays.map { max(1, $0) != t.scheduleAskDays } ?? false)
            || t.timeZoneID != zone.identifier
            || t.ladderID != ladder
            || t.repeatRule != repeats
            || t.reminderMinutes != minutes.sorted(by: >)
            || (e.priority.map { $0 != t.priority } ?? false)
            || (e.notes.map { $0 != t.notes } ?? false)
            || (board.map { $0.name != t.board?.name } ?? false)
            || (tag.map { wanted in !(t.tags ?? []).contains { $0.name == wanted.name } } ?? false)
    }

    private static func iso(_ date: Date, zone: TimeZone, allDay: Bool) -> String {
        let f = DateFormatter()
        f.timeZone = zone
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = allDay ? "yyyy-MM-dd" : "yyyy-MM-dd HH:mm"
        return f.string(from: date)
    }
}
