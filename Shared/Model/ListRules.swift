import Foundation

enum ListRules {
    static func ordered(_ tasks: [TaskItem]) -> [TaskItem] {
        tasks.sorted { a, b in
            switch (a.dueDate, b.dueDate) {
            case let (x?, y?) where x != y: return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            default:
                let order = a.title.localizedStandardCompare(b.title)
                return order == .orderedSame ? a.uid < b.uid : order == .orderedAscending
            }
        }
    }
}

extension ListRules {
    static func cutoff(daysAhead: Int, now: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: daysAhead + 1,
                      to: calendar.startOfDay(for: now)) ?? now
    }
}
