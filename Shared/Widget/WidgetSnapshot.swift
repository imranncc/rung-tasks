#if os(iOS)
import SwiftUI
import WidgetKit
import UIKit

/// Photographing the widget without a home screen.
///
/// ## Why this exists
///
/// A widget is the one surface you cannot put in front of yourself while
/// building it. It runs in an extension the debugger barely reaches, it only
/// appears once someone has long-pressed a home screen and picked it out of a
/// gallery, and until then the only way to judge it is to read the code and
/// hope. Three rounds of fixing this widget went out without anyone once
/// looking at it, which is how a widget ends up shipping with its text clipped.
///
/// So: build the same `Entry` the extension builds, hand it to the same view,
/// render it at the real pixel sizes of each family in both colour schemes, and
/// write PNGs. Run it on the Simulator and the type, spacing and system colours
/// are iOS's own, not an approximation.
///
///     Rung.app -snapshotWidgets
///
/// The files land in the app's Documents directory; `xcrun simctl get_app_container`
/// says where that is.
public enum WidgetSnapshot {

    /// Points, as WidgetKit lays them out on a 393pt-wide iPhone.
    private static let sizes: [(String, WidgetFamily, CGSize)] = [
        ("small",  .systemSmall,  CGSize(width: 158, height: 158)),
        ("medium", .systemMedium, CGSize(width: 338, height: 158)),
        ("large",  .systemLarge,  CGSize(width: 338, height: 354)),
    ]

    /// States the real store will not reproduce on demand.
    ///
    /// An empty list and a row already past its due date are both easy to get
    /// wrong and hard to catch: the first needs a term with nothing left in it,
    /// the second needs someone to wait. Built by hand so both are looked at on
    /// every run, in small as well as medium - small is the one he uses, and
    /// it is the size that clips.
    private static var syntheticCases: [(String, WidgetFamily, CGSize, Entry)] {
        let empty = Entry(date: .now, items: [], total: 0)
        let mixed = Entry(
            date: .now,
            items: [Entry.Item(id: "a", title: "Mind Map",
                               due: Date(timeIntervalSinceNow: -86_400), allDay: true),
                    Entry.Item(id: "b", title: "Summative Project Presentation",
                               due: Date(timeIntervalSinceNow: 5_400), allDay: false),
                    // Just ticked: the state you see for an hour after tapping,
                    // and the one no real store will hold still for.
                    Entry.Item(id: "c", title: "Submit Team Charter",
                               due: Date(), allDay: true, done: true),
                    Entry.Item(id: "d", title: "Quiz 5",
                               due: Date(timeIntervalSinceNow: 86_400 * 9), allDay: true)],
            total: 7)
        return [("empty",    .systemMedium, CGSize(width: 338, height: 158), empty),
                ("mixed",    .systemMedium, CGSize(width: 338, height: 158), mixed),
                ("mixed-sm", .systemSmall,  CGSize(width: 158, height: 158), mixed)]
    }

    @MainActor
    public static func writeAll(to folder: URL) -> [String] {
        var written: [String] = []

        for (name, family, size, entry) in syntheticCases {
            guard let data = png(entry: entry, family: family,
                                 size: size, scheme: .light) else { continue }
            let url = folder.appendingPathComponent("widget-\(name).png")
            try? data.write(to: url)
            written.append("\(name): synthetic")
        }

        // Every edit option the widget now offers, drawn from a fixed cast
        // rather than from the store.
        //
        // A harness that renders whatever happens to be on the machine tells
        // you nothing on the day the machine is empty - which is exactly how
        // this ran seven times against a wiped simulator and produced seven
        // identical pictures of nothing. The scope logic is unit-tested; these
        // are about layout, so they get data that is always there.
        for (name, options) in optionCases {
            let rows = WidgetLayout.rows(for: .systemMedium, size: options.textSize)
            let entry = Entry(date: .now,
                              items: Array(cast(options).prefix(rows)),
                              total: 7,
                              options: options)
            guard let data = png(entry: entry, options: options, family: .systemMedium,
                                 size: CGSize(width: 338, height: 158),
                                 scheme: .light) else { continue }
            try? data.write(to: folder.appendingPathComponent("widget-opt-\(name).png"))
            written.append("opt-\(name): \(entry.items.count) of \(rows) row(s)")
        }

        for (name, family, size) in sizes {
            let rows = WidgetLayout.rows(for: family)
            let live = WidgetData.load(limit: rows)
            // An empty store is a real state worth seeing, but it is not worth
            // seeing six times, so the family renders fall back to the fixed
            // cast when there is nothing filed. The empty case has its own
            // picture above.
            let entry = live.items.isEmpty
                ? Entry(date: .now, items: Array(cast(WidgetOptions()).prefix(rows)),
                        total: 7)
                : live
            for scheme in [ColorScheme.light, .dark] {
                let label = "\(name)-\(scheme == .light ? "light" : "dark")"
                guard let data = png(entry: entry, family: family,
                                     size: size, scheme: scheme) else {
                    written.append("\(label): RENDER FAILED")
                    continue
                }
                let url = folder.appendingPathComponent("widget-\(label).png")
                do {
                    try data.write(to: url)
                    written.append("\(label): \(Int(size.width))x\(Int(size.height)) "
                                 + "\(entry.items.count)/\(entry.total) shown")
                } catch {
                    written.append("\(label): \(error.localizedDescription)")
                }
            }
        }
        return written
    }

    /// The rows every option render is drawn from, minus the ticked one when
    /// the option under test is "don't show completed".
    private static func cast(_ options: WidgetOptions) -> [Entry.Item] {
        let rows = [
            Entry.Item(id: "a", title: "ASTROLAB 5Z09 - Mind Map",
                       course: "ASTROLAB 5Z09",
                       due: Date(timeIntervalSinceNow: -86_400), allDay: true),
            Entry.Item(id: "b", title: "GARDEN 2QQ9 - Quiz 1",
                       course: "GARDEN 2QQ9",
                       due: Date(timeIntervalSinceNow: 5_400), allDay: false),
            Entry.Item(id: "c", title: "ROBOTICS 4Z09 - Assignment 1",
                       course: "ROBOTICS 4Z09",
                       due: Date(), allDay: true, done: true),
            Entry.Item(id: "d", title: "ROBOTICS 4QQ9 - Assignment 1",
                       course: "ROBOTICS 4QQ9",
                       due: Date(timeIntervalSinceNow: 86_400 * 3), allDay: true),
            Entry.Item(id: "e", title: "ASTROLAB 5Z09 - Progress Report 2",
                       course: "ASTROLAB 5Z09",
                       due: Date(timeIntervalSinceNow: 86_400 * 9), allDay: true),
        ]
        return options.showCompleted ? rows : rows.filter { !$0.done }
    }

    /// The edit options, one render each.
    private static var optionCases: [(String, WidgetOptions)] {
        [("today",      WidgetOptions(scope: .today)),
         ("next7",      WidgetOptions(scope: .next7)),
         ("inbox",      WidgetOptions(scope: .inbox)),
         ("nodone",     WidgetOptions(scope: .upcoming, showCompleted: false)),
         ("nobox",      WidgetOptions(scope: .upcoming, showCheckbox: false)),
         ("text-small", WidgetOptions(scope: .upcoming, textSize: .small)),
         ("text-large", WidgetOptions(scope: .upcoming, textSize: .large))]
    }

    @MainActor
    private static func png(entry: Entry, options: WidgetOptions = WidgetOptions(),
                            family: WidgetFamily,
                            size: CGSize, scheme: ColorScheme) -> Data? {
        // The real container: a rounded, tinted panel with WidgetKit's default
        // content margins. Rendering the bare view would flatter it - the
        // margins are exactly where clipping shows up.
        let view = ZStack {
            Rectangle().fill(scheme == .dark ? Color(white: 0.11) : Color(white: 0.92))
            RungWidgetView(entry: entry, options: options, forcedFamily: family)
                .padding(16)
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .environment(\.colorScheme, scheme)

        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        renderer.isOpaque = false
        return renderer.uiImage?.pngData()
    }
}
#endif
