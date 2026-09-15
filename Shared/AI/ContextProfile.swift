import Foundation

/// What the assistant works out about you by reading your own tasks.
///
/// This replaces anything you'd otherwise have to tell it. If every NOVA item
/// you own is a Quiz ladder due at 22:00 and titled "NOVA 1NZ7 - Quiz N", then
/// a screenshot saying only "Test 2 is Nov 18" has everything it needs: the
/// course, the shape of the title, the ladder, the time.
public struct CourseProfile: Sendable, Equatable {
    public var course: String
    public var openCount: Int
    public var totalCount: Int
    /// Ladders used on this course's tasks, most-used first.
    public var ladders: [Tally]
    /// Due times as "HH:mm", most-used first.
    public var dueTimes: [Tally]
    /// The list these tasks sit in, most common first.
    public var lists: [Tally]
    /// A few real titles, newest first, so naming can be copied rather than guessed.
    public var titles: [String]
    /// Titles that look like a numbered series, e.g. "Quiz" from "NOVA - Quiz 5".
    public var series: [Tally]

    public struct Tally: Sendable, Equatable {
        public var value: String
        public var count: Int
    }
}

public enum ContextProfile {

    /// Builds one profile per course from the tasks themselves.
    public static func profiles(from items: [AssistSnapshot.Item],
                                zone: TimeZone) -> [CourseProfile] {
        let grouped = Dictionary(grouping: items.filter { $0.course?.isEmpty == false }) {
            $0.course ?? ""
        }
        return grouped.map { course, rows in
            CourseProfile(
                course: course,
                openCount: rows.filter { !$0.completed }.count,
                totalCount: rows.count,
                ladders: tally(rows.compactMap(\.ladder)),
                dueTimes: tally(rows.compactMap { $0.due.map { time(of: $0, zone: zone) } }),
                lists: tally(rows.compactMap(\.list)),
                titles: Array(rows.sorted { ($0.due ?? .distantPast) > ($1.due ?? .distantPast) }
                    .map(\.title).prefix(5)),
                series: tally(rows.compactMap { seriesName(of: $0.title) }))
        }
        .sorted { $0.openCount > $1.openCount }
    }

    /// The same read across everything, for a task with no course attached yet.
    public static func overall(from items: [AssistSnapshot.Item],
                               zone: TimeZone) -> CourseProfile {
        CourseProfile(
            course: "(everything)",
            openCount: items.filter { !$0.completed }.count,
            totalCount: items.count,
            ladders: tally(items.compactMap(\.ladder)),
            dueTimes: tally(items.compactMap { $0.due.map { time(of: $0, zone: zone) } }),
            lists: tally(items.compactMap(\.list)),
            titles: Array(items.sorted { ($0.due ?? .distantPast) > ($1.due ?? .distantPast) }
                .map(\.title).prefix(5)),
            series: tally(items.compactMap { seriesName(of: $0.title) }))
    }

    // MARK: Pieces

    static func tally(_ values: [String]) -> [CourseProfile.Tally] {
        var counts: [String: Int] = [:]
        for v in values where !v.isEmpty { counts[v, default: 0] += 1 }
        return counts
            .map { CourseProfile.Tally(value: $0.key, count: $0.value) }
            // Count first, then name, so the order is stable run to run.
            .sorted { $0.count == $1.count ? $0.value < $1.value : $0.count > $1.count }
    }

    static func time(of date: Date, zone: TimeZone) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let c = cal.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    /// "NOVA 1NZ7 - Quiz 5" -> "Quiz". Lets the assistant see that Test 2 belongs
    /// to the same series as Test 1 without being told.
    static func seriesName(of title: String) -> String? {
        guard let dash = title.range(of: " - ") else { return nil }
        let item = title[dash.upperBound...].trimmingCharacters(in: .whitespaces)
        let parts = item.split(separator: " ")
        guard parts.count >= 2, Int(parts[parts.count - 1]) != nil else { return nil }
        return parts.dropLast().joined(separator: " ")
    }

    // MARK: Rendering

    /// How a profile reaches the model. Plain lines, because that is what it
    /// reads best, and counts included so it can weigh a pattern against a
    /// one-off.
    public static func describe(_ p: CourseProfile) -> String {
        var out = "\(p.course) - \(p.openCount) open, \(p.totalCount) total"
        func line(_ label: String, _ t: [CourseProfile.Tally]) {
            guard !t.isEmpty else { return }
            let body = t.prefix(4).map { "\($0.value) x\($0.count)" }.joined(separator: ", ")
            out += "\n    \(label): \(body)"
        }
        line("ladders", p.ladders)
        line("due times", p.dueTimes)
        line("lists", p.lists)
        line("series", p.series)
        if !p.titles.isEmpty {
            out += "\n    titles: " + p.titles.map { "\"\($0)\"" }.joined(separator: ", ")
        }
        return out
    }
}
