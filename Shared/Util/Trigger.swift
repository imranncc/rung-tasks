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
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if s.hasPrefix("TRIGGER:") { s.removeFirst(8) }
        if s == "PT0S" || s == "PT0M" { self.init(minutesBefore: 0); return }
        guard s.hasPrefix("-P") else { return nil }
        s.removeFirst(2)
        let inWeeks = s.hasSuffix("W")
        let parts = s.split(separator: "T", omittingEmptySubsequences: false)
        guard !parts.isEmpty, parts.count <= 2 else { return nil }
        var total = 0
        func add(_ text: Substring, scale: Int) -> Bool {
            guard !text.isEmpty, text.allSatisfy({ $0.isASCII && $0.isNumber }),
                  let n = Int(text), n <= (Int.max - total) / scale else { return false }
            total += n * scale
            return true
        }
        if !parts[0].isEmpty {
            guard parts[0].last == (inWeeks ? "W" : "D"),
                  add(parts[0].dropLast(), scale: inWeeks ? 10080 : 1440) else { return nil }
        } else if parts.count == 1 { return nil }
        if parts.count == 2 {
            var time = parts[1]
            guard !inWeeks, !time.isEmpty else { return nil }
            for (unit, scale) in [(Character("H"), 60), (Character("M"), 1)] {
                if let end = time.firstIndex(of: unit) {
                    guard add(time[..<end], scale: scale) else { return nil }
                    time = time[time.index(after: end)...]
                }
            }
            if time.hasSuffix("S") {
                let seconds = time.dropLast()
                guard seconds.allSatisfy({ $0.isASCII && $0.isNumber }),
                      let n = Int(seconds), n % 60 == 0, n / 60 <= Int.max - total else { return nil }
                total += n / 60
            } else if !time.isEmpty { return nil }
        }
        self.init(minutesBefore: total)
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
            let m = minutesBefore % 60
            if m != 0 { return "\(d)d " + (h > 0 ? "\(h)h " : "") + "\(m)m early" }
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
            if minutesBefore % 60 != 0 { return "\(minutesBefore / 60)h\(minutesBefore % 60)m" }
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
