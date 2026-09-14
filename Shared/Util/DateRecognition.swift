import Foundation

/// TickTick's "Date Recognition": pull a date out of typed text and strip the
/// words that produced it, so "NOVA - Quiz 7 friday 10pm" becomes
/// "NOVA - Quiz 7" due Friday at 22:00.
public enum DateRecognition {

    public struct Result {
        public let cleanedTitle: String
        public let date: Date?
    }

    public static func parse(_ text: String, now: Date = .now,
                             calendar: Calendar = .current) -> Result {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else {
            return Result(cleanedTitle: text, date: nil)
        }
        let range = NSRange(text.startIndex..., in: text)
        let matches = detector.matches(in: text, range: range)

        // Only trust a match that sits at the tail of the string - mid-sentence
        // dates are usually part of the title ("Lab 3 Report").
        guard let match = matches.last,
              let matchRange = Range(match.range, in: text),
              let date = match.date,
              text.distance(from: matchRange.upperBound, to: text.endIndex) <= 1
        else {
            return Result(cleanedTitle: text, date: nil)
        }

        var cleaned = text
        cleaned.removeSubrange(matchRange)
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        cleaned = cleaned.trimmingCharacters(in: CharacterSet(charactersIn: "-–—,·"))
            .trimmingCharacters(in: .whitespaces)

        // A bare day with no time lands at your house default of 23:59.
        var resolved = date
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        if (parts.hour ?? 0) == 0 && (parts.minute ?? 0) == 0 {
            resolved = calendar.date(bySettingHour: 23, minute: 59, second: 0, of: date) ?? date
        }

        return Result(cleanedTitle: cleaned.isEmpty ? text : cleaned, date: resolved)
    }
}
