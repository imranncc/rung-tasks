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
        let midnight = Calendar.current.startOfDay(for: now.addingTimeInterval(86_400))
        let nextDue = entry.items.filter { !$0.done && $0.due > now }.map(\.due).min()
        var wake = min(nextDue ?? midnight, midnight)

        // A ticked row lingers for a few seconds and then has to go. That used
        // to be a reload request an hour out, which WidgetKit is free to honour
        // late, so rows stayed struck through for hours. The cleared state is
        // now a second entry in this timeline, drawn at its own date.
        var entries = [entry]
        if let clears = entry.clearsAt, clears > now {
            let later = WidgetData.load(limit: WidgetLayout.rows(for: context.family,
                                                                 size: configuration.textSize),
                                        options: configuration,
                                        now: clears.addingTimeInterval(0.5))
            entries.append(later)
            if let again = later.clearsAt { wake = min(wake, again) }
        }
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
