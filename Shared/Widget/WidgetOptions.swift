import AppIntents
import WidgetKit
import SwiftUI

// MARK: - What long-press "Edit Widget" offers
//
// A StaticConfiguration widget has no edit screen at all: long-pressing it
// gives you Remove and nothing else. TickTick's has a list picker, a completed
// toggle, a checkbox toggle and a text size, and the absence of any of that was
// the whole of "there's no way for me to edit the widget". These are the same
// four, which means the widget has to be an AppIntentConfiguration.

/// Which list the widget draws.
public enum WidgetScope: String, AppEnum, Sendable {
    case upcoming, today, next7, inbox

    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "List"
    public static let caseDisplayRepresentations: [WidgetScope: DisplayRepresentation] = [
        .upcoming: "Upcoming",
        .today:    "Today",
        .next7:    "Next 7 Days",
        .inbox:    "Inbox",
    ]

    /// The words at the top of the widget, in the accent colour.
    public var title: String {
        switch self {
        case .upcoming: "Upcoming"
        case .today:    "Today"
        case .next7:    "Next 7 Days"
        case .inbox:    "Inbox"
        }
    }
}

/// How large the rows read.
public enum WidgetTextSize: String, AppEnum, Sendable {
    case small, medium, large

    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Text size"
    public static let caseDisplayRepresentations: [WidgetTextSize: DisplayRepresentation] = [
        .small:  "Small",
        .medium: "Medium",
        .large:  "Large",
    ]

    /// A multiplier rather than a point size: every row already picks a size
    /// from its family, and this scales that rather than overriding it.
    public var scale: CGFloat {
        switch self {
        case .small:  0.88
        case .medium: 1.0
        case .large:  1.14
        }
    }

    /// Bigger text means fewer rows, or it clips - which is the bug that the
    /// snapshot harness exists to catch.
    public var rowAllowance: Double {
        switch self {
        case .small:  1.15
        case .medium: 1.0
        case .large:  0.82
        }
    }
}

public struct WidgetOptions: WidgetConfigurationIntent {
    public static let title: LocalizedStringResource = "Upcoming"
    public static let description = IntentDescription("Choose what this widget shows.")

    @Parameter(title: "List", default: .upcoming)
    public var scope: WidgetScope

    @Parameter(title: "Show Completed", default: false)
    public var showCompleted: Bool

    @Parameter(title: "Show Checkbox", default: true)
    public var showCheckbox: Bool

    @Parameter(title: "Text Size", default: .medium)
    public var textSize: WidgetTextSize

    public init() {}

    public init(scope: WidgetScope, showCompleted: Bool = false,
                showCheckbox: Bool = true, textSize: WidgetTextSize = .medium) {
        self.scope = scope
        self.showCompleted = showCompleted
        self.showCheckbox = showCheckbox
        self.textSize = textSize
    }
}
