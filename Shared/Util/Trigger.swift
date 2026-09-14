import Foundation

/// RFC 5545 relative TRIGGER values, the format TickTick, iCalendar and Google
/// Calendar all store reminders in. We keep the same representation so data
/// moves between all of them without translation.
///
///     TRIGGER:-PT2880M   ->  2880 minutes before due
///     TRIGGER:PT0S       ->  at the due time
///     TRIGGER:-P1DT12H   ->  2160 minutes before due
public struct Trigger: Hashable, Codable, Sendable {
    /// Minutes *before* the due date. 0 means "at due time".
    public var minutesBefore: Int

    public init(minutesBefore: Int) {
        self.minutesBefore = max(0, minutesBefore)
    }

    // MARK: Parsing

    public init?(rfc5545 raw: String) {
        var s = raw.trimmingCharacters(in: .whitespaces).uppercased()
        if let r = s.range(of: "TRIGGER:") { s.removeSubrange(r) }
        // Strip any parameters TickTick doesn't use but other sources might.
        if let semi = s.firstIndex(of: ";") { s = String(s[s.index(after: semi)...]) }

        var negative = false
        if s.hasPrefix("-") { negative = true; s.removeFirst() }
        else if s.hasPrefix("+") { s.removeFirst() }
        guard s.hasPrefix("P") else { return nil }
        s.removeFirst()

        var total = 0
        var number = ""
        var inTime = false
        for ch in s {
            switch ch {
            case "T": inTime = true; number = ""
            case "0"..."9": number.append(ch)
            case "W": total += (Int(number) ?? 0) * 7 * 24 * 60; number = ""
            case "D": total += (Int(number) ?? 0) * 24 * 60;     number = ""
            case "H": total += (Int(number) ?? 0) * 60;          number = ""
            case "M":
                // M before T is months (we treat as unsupported); after T it's minutes.
                guard inTime else { return nil }
                total += Int(number) ?? 0; number = ""
            case "S": total += (Int(number) ?? 0) / 60;          number = ""
            default: return nil
            }
        }
        // A positive trigger fires *after* the due date; we don't model those.
        self.init(minutesBefore: negative ? total : 0)
    }

    // MARK: Serialising

    public var rfc5545: String {
        minutesBefore == 0 ? "TRIGGER:PT0S" : "TRIGGER:-PT\(minutesBefore)M"
    }

    /// Minutes-before, the way Google Calendar's `reminders.overrides` wants it.
    public var googleMinutes: Int { minutesBefore }

    // MARK: Display

    /// Matches TickTick's own wording, so the UI reads identically.
    public var label: String {
        switch minutesBefore {
        case 0: return "On time"
        case ..<60:
            return "\(minutesBefore) minute\(minutesBefore == 1 ? "" : "s") early"
        case ..<(24 * 60):
            let h = minutesBefore / 60
            let m = minutesBefore % 60
            return m == 0 ? "\(h) hour\(h == 1 ? "" : "s") early"
                          : "\(h)h \(m)m early"
        default:
            let d = minutesBefore / (24 * 60)
            let h = (minutesBefore % (24 * 60)) / 60
            if h == 0 { return "\(d) day\(d == 1 ? "" : "s") early" }
            return "\(d)d \(h)h early"
        }
    }

    /// Compact form for dense UI - "2d", "18h", "1h", "at due".
    public var shortLabel: String {
        switch minutesBefore {
        case 0: return "at due"
        case ..<60: return "\(minutesBefore)m"
        case ..<(24 * 60):
            let h = minutesBefore / 60
            return minutesBefore % 60 == 0 ? "\(h)h" : "\(h)h\(minutesBefore % 60)m"
        default:
            let d = minutesBefore / (24 * 60)
            return minutesBefore % (24 * 60) == 0 ? "\(d)d" : "\(minutesBefore / 60)h"
        }
    }

    public func fireDate(due: Date) -> Date {
        due.addingTimeInterval(-Double(minutesBefore) * 60)
    }

    // MARK: Presets - exactly the options TickTick's picker offers
    public static let onTime      = Trigger(minutesBefore: 0)
    public static let fiveMin     = Trigger(minutesBefore: 5)
    public static let thirtyMin   = Trigger(minutesBefore: 30)
    public static let oneHour     = Trigger(minutesBefore: 60)
    public static let threeHours  = Trigger(minutesBefore: 180)
    public static let sixHours    = Trigger(minutesBefore: 360)
    public static let eightHours  = Trigger(minutesBefore: 480)
    public static let twelveHours = Trigger(minutesBefore: 720)
    public static let eighteenHrs = Trigger(minutesBefore: 1080)
    public static let oneDay      = Trigger(minutesBefore: 1440)
    public static let thirtyHours = Trigger(minutesBefore: 1800)
    public static let twoDays     = Trigger(minutesBefore: 2880)
    public static let threeDays   = Trigger(minutesBefore: 4320)
    public static let fiveDays    = Trigger(minutesBefore: 7200)

    /// The picker's standing list, in TickTick's order.
    public static let presets: [Trigger] = [
        .onTime, .fiveMin, .thirtyMin, .oneHour, .twelveHours, .eighteenHrs, .oneDay, .twoDays
    ]
}

extension Trigger: Comparable {
    /// Sorts furthest-out first, the way a ladder reads.
    public static func < (a: Trigger, b: Trigger) -> Bool { a.minutesBefore > b.minutesBefore }
}
