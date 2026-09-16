import Foundation

/// How a deadline recurs. Stored as a short string on the task so SwiftData and
/// CloudKit only ever see a primitive.
///
///     never · daily · weekdays · weekly · biweekly · monthly · yearly
///     every:3:day   every:2:week   every:6:month
public enum RepeatRule: Hashable, Sendable {
    case never
    case daily
    case weekdays
    case weekly
    case biweekly
    case monthly
    case yearly
    case every(Int, Unit)

    public enum Unit: String, CaseIterable, Identifiable, Sendable {
        case day, week, month, year
        public var id: String { rawValue }
        public var plural: String { rawValue + "s" }
        var component: Calendar.Component {
            switch self { case .day: .day; case .week: .weekOfYear; case .month: .month; case .year: .year }
        }
    }

    // MARK: Storage

    public var raw: String {
        switch self {
        case .never:    "never"
        case .daily:    "daily"
        case .weekdays: "weekdays"
        case .weekly:   "weekly"
        case .biweekly: "biweekly"
        case .monthly:  "monthly"
        case .yearly:   "yearly"
        case .every(let n, let u): "every:\(n):\(u.rawValue)"
        }
    }

    public init(raw: String?) {
        switch raw {
        case "daily":    self = .daily
        case "weekdays": self = .weekdays
        case "weekly":   self = .weekly
        case "biweekly": self = .biweekly
        case "monthly":  self = .monthly
        case "yearly":   self = .yearly
        default:
            let parts = (raw ?? "").split(separator: ":", omittingEmptySubsequences: false)
            if parts.count == 3, parts[0] == "every",
               let n = Int(parts[1]), n > 0, let u = Unit(rawValue: String(parts[2])) {
                self = .every(n, u)
            } else {
                self = .never
            }
        }
    }

    /// Parses what a person would actually write in an import file.
    ///
    /// `init(raw:)` only accepts the stored form, which is right for the store
    /// and useless for a hand-written file - nobody types "every:2:week". This
    /// takes the labels too, singular or plural, with or without the "every".
    /// Returns nil for something it cannot read, so the importer can refuse the
    /// row rather than silently filing a lecture that never repeats.
    public static func parse(_ text: String) -> RepeatRule? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !t.isEmpty else { return nil }

        switch t {
        case "never", "none", "no":                   return .never
        case "daily", "every day", "day":             return .daily
        case "weekdays", "every weekday", "weekday":  return .weekdays
        case "weekly", "every week", "week":          return .weekly
        case "biweekly", "fortnightly", "every 2 weeks", "every other week":
            return .biweekly
        case "monthly", "every month", "month":       return .monthly
        case "yearly", "annually", "every year", "year": return .yearly
        default: break
        }

        // The stored form, so a report can be fed back in as a file.
        let stored = RepeatRule(raw: t)
        if stored != .never { return stored }

        // "every 3 days", "every 2 weeks"
        let words = t.split(separator: " ").map(String.init)
        if words.count == 3, words[0] == "every", let n = Int(words[1]) {
            let unit = words[2].hasSuffix("s") ? String(words[2].dropLast()) : words[2]
            if let u = Unit(rawValue: unit), n >= 1 { return .every(n, u) }
        }
        return nil
    }

    // MARK: Display

    public var label: String {
        switch self {
        case .never:    "Never"
        case .daily:    "Every day"
        case .weekdays: "Every weekday"
        case .weekly:   "Every week"
        case .biweekly: "Every 2 weeks"
        case .monthly:  "Every month"
        case .yearly:   "Every year"
        case .every(let n, let u): n == 1 ? "Every \(u.rawValue)" : "Every \(n) \(u.plural)"
        }
    }

    public var isRepeating: Bool { self != .never }

    /// The standing choices offered in the picker, before "Custom".
    public static let presets: [RepeatRule] =
        [.never, .daily, .weekdays, .weekly, .biweekly, .monthly, .yearly]

    // MARK: Advancing

    /// The next due date after `date`, or nil when the rule doesn't repeat.
    public func next(after date: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case .never:
            return nil
        case .daily:
            return calendar.date(byAdding: .day, value: 1, to: date)
        case .weekdays:
            var d = date
            repeat {
                guard let stepped = calendar.date(byAdding: .day, value: 1, to: d) else { return nil }
                d = stepped
            } while calendar.isDateInWeekend(d)
            return d
        case .weekly:
            return calendar.date(byAdding: .weekOfYear, value: 1, to: date)
        case .biweekly:
            return calendar.date(byAdding: .weekOfYear, value: 2, to: date)
        case .monthly:
            return calendar.date(byAdding: .month, value: 1, to: date)
        case .yearly:
            return calendar.date(byAdding: .year, value: 1, to: date)
        case .every(let n, let u):
            return calendar.date(byAdding: u.component, value: max(1, n), to: date)
        }
    }
}
