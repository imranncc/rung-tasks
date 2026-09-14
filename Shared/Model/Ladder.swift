import Foundation

/// A named stack of reminders applied to a task as a unit.
public struct Ladder: Identifiable, Hashable, Codable, Sendable {
    public var id: String
    public var name: String
    public var triggers: [Trigger]

    public init(id: String, name: String, minutes: [Int]) {
        self.id = id
        self.name = name
        self.triggers = minutes.map(Trigger.init(minutesBefore:)).sorted()
    }

    public var summary: String {
        triggers.map(\.shortLabel).joined(separator: " · ")
    }

    // MARK: The five

    public static let assignment = Ladder(
        id: "assignment", name: "Assignment / Test",
        minutes: [2880, 1440, 1080, 720, 60])

    public static let quiz = Ladder(
        id: "quiz", name: "Quiz",
        minutes: [720, 480, 180, 60])

    public static let reflection = Ladder(
        id: "reflection", name: "Reflection",
        minutes: [1800, 1440, 720, 480, 180])

    public static let presentation = Ladder(
        id: "presentation", name: "Presentation",
        minutes: [4320, 2880, 1440, 1080, 720])

    public static let longLead = Ladder(
        id: "longlead", name: "Long lead",
        minutes: [7200, 4320, 1800, 480, 0])

    public static let all: [Ladder] = [.assignment, .quiz, .reflection, .presentation, .longLead]

    /// Accepts either form, because both are in the wild.
    ///
    /// `ladderID` was written two ways for months: `apply(_ ladder:)` stored
    /// the id ("assignment") while `apply(_ preset:)` and the importer stored
    /// the display name ("Assignment / Test"). A task imported with a ladder
    /// therefore lost its checkmark the moment its reminders were touched,
    /// because editing them re-derived the id form while the picker compared
    /// against the name. The stored form is now the name everywhere - see
    /// `Reconcile` for the migration - and this still reads the old one so a
    /// store that has not been through a launch yet is not wrong in the
    /// meantime.
    public static func named(_ idOrName: String?) -> Ladder? {
        guard let key = idOrName?.trimmingCharacters(in: .whitespaces), !key.isEmpty else { return nil }
        return all.first { $0.id.caseInsensitiveCompare(key) == .orderedSame }
            ?? all.first { $0.name.caseInsensitiveCompare(key) == .orderedSame }
    }

    /// Identify which ladder a set of triggers corresponds to, if any.
    public static func matching(_ triggers: [Trigger]) -> Ladder? {
        let key = Set(triggers.map(\.minutesBefore))
        return all.first { Set($0.triggers.map(\.minutesBefore)) == key }
    }
}
