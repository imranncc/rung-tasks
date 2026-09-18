import WidgetKit
import SwiftUI
import SwiftData
import AppIntents

// The Entry, the view, the intents and the options live in Shared/Widget, so
// the app can render them too. Everything a widget extension alone can host is
// here.

struct Provider: AppIntentTimelineProvider {
    typealias Intent = WidgetOptions

    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, items: [], total: 0)
    }

    func snapshot(for configuration: WidgetOptions, in context: Context) async -> Entry {
        WidgetData.load(limit: WidgetLayout.rows(for: context.family,
                                                 size: configuration.textSize),
                        options: configuration)
    }

    func timeline(for configuration: WidgetOptions, in context: Context) async -> Timeline<Entry> {
        let now = Date.now
        let entry = WidgetData.load(limit: WidgetLayout.rows(for: context.family,
                                                             size: configuration.textSize),
                                    options: configuration,
                                    now: now)

        // The only things that change a row without the store changing are the
        // wording ("Today" becoming "Yesterday") and a task going overdue. The
        // first happens at midnight, the second at the soonest due instant.
        // Waking hourly for a view that can only change twice was waste.
        let midnight = ListRules.cutoff(daysAhead: 0, now: now, calendar: .current)
        let nextDue = entry.items.filter { !$0.done && $0.due > now }.map(\.due).min()
        var wake = min(nextDue ?? midnight, midnight)

        // Include every visible expiry in the current timeline.
        let entries = WidgetData.timeline(starting: entry) { instant in
            WidgetData.load(limit: WidgetLayout.rows(for: context.family, size: configuration.textSize),
                            options: configuration, now: instant)
        }
        if let pending = entries.last?.clearsAt { wake = min(wake, pending) }
        return Timeline(entries: entries, policy: .after(wake))
    }
}

// MARK: - Widget

struct RungWidget: Widget {
    var body: some WidgetConfiguration {
        // AppIntentConfiguration rather than StaticConfiguration: a static one
        // has no edit screen at all, so long-pressing the widget offered Remove
        // and nothing else. This is what puts List, Show Completed, Show
        // Checkbox and Text Size behind "Edit Widget".
        AppIntentConfiguration(kind: "RungWidget",
                               intent: WidgetOptions.self,
                               provider: Provider()) { entry in
            RungWidgetView(entry: entry, options: entry.options)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Upcoming")
        .description("Your next deadlines, tickable without opening the app.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct RungWidgetBundle: WidgetBundle {
    var body: some Widget { RungWidget() }
}
