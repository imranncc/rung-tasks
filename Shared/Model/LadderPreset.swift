import Foundation
import SwiftData

/// A named stack of reminders, stored rather than hard-coded, so you can add
/// your own and they sync with everything else.
@Model
public final class LadderPreset {
    public var name: String = ""
    /// Minutes before due, furthest-out first.
    public var minutes: [Int] = []
    public var sortIndex: Int = 0
    public var isBuiltIn: Bool = false

    public init(name: String, minutes: [Int], sortIndex: Int = 0, isBuiltIn: Bool = false) {
        self.name = name
        self.minutes = minutes.sorted(by: >)
        self.sortIndex = sortIndex
        self.isBuiltIn = isBuiltIn
    }

    public var triggers: [Trigger] { minutes.map(Trigger.init(minutesBefore:)).sorted() }

    public var summary: String { triggers.map(\.shortLabel).joined(separator: " · ") }

    /// Five built-in examples, used to seed a fresh store.
    public static var builtIns: [LadderPreset] {
        Ladder.all.enumerated().map { i, l in
            LadderPreset(name: l.name, minutes: l.triggers.map(\.minutesBefore),
                         sortIndex: i, isBuiltIn: true)
        }
    }
}
