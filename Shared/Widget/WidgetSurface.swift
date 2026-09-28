import SwiftUI
import WidgetKit
import AppIntents
import SwiftData

// MARK: - Doing things from the widget
//
// A widget you can only read is a worse version of the app icon. TickTick's
// has a checkbox on every row and a plus in the corner, so the common case -
// "that's done" - never needs the app opened at all. WidgetKit allows exactly
// two interactive controls, Button and Toggle, each backed by an AppIntent.
// These are those.

/// Ticks a task off from the widget, or back on.
public struct ToggleTaskIntent: AppIntent {
    public static let title: LocalizedStringResource = "Toggle task"
    public static let isDiscoverable = false

    @Parameter(title: "Task") public var uid: String

    public init() { uid = "" }
    public init(uid: String) { self.uid = uid }

    @MainActor
    public func perform() async throws -> some IntentResult {
        guard let container = try? RungStore.container() else { return .result() }
        let context = ModelContext(container)
        if WidgetAction.toggle(uid: uid, in: context) {
            // The notification queue has to hear about it too. This used to
            // reload the widget and nothing else, so a task ticked off from the
            // home screen went on firing its remaining reminders until the app
            // was next opened. refresh() drops the pending ones, clears any
            // already delivered, re-adds them on an undo, and reloads the widget.
            await NotificationScheduler.shared.refresh(context: context)
        }
        return .result()
    }
}

/// What the checkbox does, kept apart from the intent that triggers it.
///
/// An AppIntent reaches for the shared store itself, which would make the one
/// thing worth checking - that a tap ticks the right task, and rolls a
/// repeating one forward rather than closing it - impossible to test without
/// writing to the real store. The decision lives here and takes its context.
public enum WidgetAction {
    static func spokenAction(title: String, done: Bool) -> String {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return (done ? "Reopen " : "Complete ") + (name.isEmpty ? "task" : name)
    }

    @discardableResult
    public static func toggle(uid: String, in context: ModelContext) -> Bool {
        guard !uid.isEmpty else { return false }
        // Fetched whole and matched in memory: #Predicate cannot close over a
        // captured String on every OS this ships to, and the list a widget
        // draws from is small enough that it does not matter.
        let all = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
        let matches = all.filter { $0.uid == uid }
        guard matches.count == 1, let task = matches.first else { return false }

        if task.isCompleted {
            // A ticked row stays on screen for a while, so the tap that put it
            // there has to be undoable from the same place. Without this a
            // mis-tap on a home screen costs a trip into the app.
            task.isCompleted = false
            task.completedAt = nil
        } else {
            // completeOrRecur rather than a bare flag: a repeating task should
            // roll forward from the widget exactly as it does from the list.
            _ = task.completeOrRecur()
        }
        task.modifiedAt = .now
        do { try context.save(); return true }
        catch { return false }
    }

    /// How long a ticked row lingers before the list closes over it.
    ///
    /// Long enough to see the tick land and undo a mis-tap, short enough that
    /// the row visibly goes. It was an hour, which on a home screen reads as
    /// "ticking does nothing". Matches the app list's linger. The timeline
    /// carries an entry for the moment it expires, so this is exact rather
    /// than a reload request WidgetKit may honour late.
    public static let completedGrace: TimeInterval = 4
}

/// The plus in the corner. Opens the app with the add field already focused,
/// which is as close to TickTick's behaviour as a widget is allowed to get.
public struct AddTaskIntent: AppIntent {
    public static let title: LocalizedStringResource = "Add task"
    public static let isDiscoverable = false
    public static let openAppWhenRun = true

    public init() {}

    public func perform() async throws -> some IntentResult {
        RungStore.defaults.set(true, forKey: RungStore.widgetWantsAddKey)
        return .result()
    }
}

// MARK: - What one render needs

public struct Entry: TimelineEntry {
    public let date: Date
    public let items: [Item]
    public let total: Int

    /// The widget's own settings travel with the entry.
    ///
    /// An AppIntentConfiguration hands its content closure the entry and
    /// nothing else, so anything the view needs from the configuration has to
    /// arrive this way or not at all.
    public let options: WidgetOptions

    /// When the earliest ticked row on screen is due to leave, if any.
    public let clearsAt: Date?

    /// The chosen list's name, which is also the widget's heading.
    public var title: String { options.scope.title }

    public init(date: Date, items: [Item], total: Int,
                options: WidgetOptions = WidgetOptions(),
                clearsAt: Date? = nil) {
        self.date = date
        self.clearsAt = clearsAt
        // Completed rows sink, here rather than at the call site.
        //
        // They used to keep their place in date order, which put things ticked
        // off days ago above things still owed - and a checklist whose top rows
        // are already done is worse than one showing fewer items, because you
        // stop reading it. TickTick files them under a Completed heading; a
        // widget has no room for a heading, so they go last and fall off the
        // end first.
        //
        // It is in the initialiser because the snapshot harness builds entries
        // directly, so a sort at the loading end left the harness able to
        // render an arrangement the real widget cannot produce - which is the
        // one thing a harness must never do.
        self.items = items.sorted { a, b in
            if a.done != b.done { return !a.done }
            if a.due != b.due { return a.due < b.due }
            let order = a.title.localizedStandardCompare(b.title)
            return order == .orderedSame ? a.id < b.id : order == .orderedAscending
        }
        self.total = total
        self.options = options
    }

    public struct Item: Identifiable {
        public let id: String
        public let title: String
        /// The course, when the title carries one. Only the small family uses
        /// it; everywhere wider shows the whole title on one line.
        public let course: String?
        public let due: Date
        public let allDay: Bool
        public let done: Bool

        public init(id: String, title: String, course: String? = nil,
                    due: Date, allDay: Bool, done: Bool = false) {
            self.id = id; self.title = title; self.course = course
            self.due = due; self.allDay = allDay; self.done = done
        }
    }
}

/// How many rows a size holds.
///
/// Measured against rendered snapshots rather than guessed: the numbers before
/// these overflowed the frame, and SwiftUI centres an overflowing VStack, so
/// the header was sliced off the top and the last row off the bottom at once.
public enum WidgetLayout {
    public static func rows(for family: WidgetFamily,
                            size: WidgetTextSize = .medium) -> Int {
        let base: Int = switch family {
        case .systemSmall:  3
        case .systemMedium: 4
        default:            10
        }
        // Larger text has to mean fewer rows. Keeping the count fixed is how
        // the bottom row ends up sliced in half, which is the exact failure
        // the snapshot harness was built to catch.
        return max(1, Int((Double(base) * size.rowAllowance).rounded(.down)))
    }
}

// MARK: - The widget

public struct RungWidgetView: View {
    let entry: Entry
    let options: WidgetOptions

    /// Set only by the snapshot harness; WidgetKit's own value is read-only.
    var forcedFamily: WidgetFamily?

    @Environment(\.widgetFamily) private var hostFamily

    public init(entry: Entry,
                options: WidgetOptions = WidgetOptions(),
                forcedFamily: WidgetFamily? = nil) {
        self.entry = entry
        self.options = options
        self.forcedFamily = forcedFamily
    }

    private var family: WidgetFamily { forcedFamily ?? hostFamily }
    private var visible: Int { WidgetLayout.rows(for: family, size: options.textSize) }
    private var small: Bool { family == .systemSmall }
    private var scale: CGFloat { options.textSize.scale }

    public var body: some View {
        VStack(alignment: .leading, spacing: small ? 10 : 13) {
            header
            if entry.items.isEmpty {
                Spacer(minLength: 0)
                HStack {
                    Spacer()
                    VStack(spacing: 6) {
                        Image(systemName: "checkmark.circle")
                            .font(.system(size: 26, weight: .light))
                            .foregroundStyle(.tertiary)
                        Text("All clear")
                            .font(.system(size: 12 * scale))
                            .foregroundStyle(.tertiary)
                    }
                    Spacer()
                }
                Spacer(minLength: 0)
            } else {
                ForEach(entry.items.prefix(visible)) { item in
                    WidgetTaskRow(item: item, small: small, now: entry.date,
                                  scale: scale, showBox: options.showCheckbox)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// The list's name and how much is in it, then the plus - the shape every
    /// list widget on the platform uses, and the one TickTick uses.
    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(entry.title)
                .font(.system(size: (small ? 16 : 18) * scale, weight: .semibold))
                .foregroundStyle(Color.accentColor)
            if entry.total > 0 {
                Text("\(entry.total)")
                    .font(.system(size: (small ? 12 : 13) * scale, weight: .medium))
                    .foregroundStyle(Color.accentColor.opacity(0.7))
            }
            Spacer(minLength: 0)
            Button(intent: AddTaskIntent()) {
                Image(systemName: "plus")
                    .font(.system(size: (small ? 15 : 17) * scale, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add task")
        }
    }
}

/// One line of a checklist: tick it, read it, see when it is due.
public struct WidgetTaskRow: View {
    let item: Entry.Item
    let small: Bool
    let now: Date
    let scale: CGFloat
    let showBox: Bool

    public init(item: Entry.Item, small: Bool, now: Date,
                scale: CGFloat = 1, showBox: Bool = true) {
        self.item = item; self.small = small; self.now = now
        self.scale = scale; self.showBox = showBox
    }

    /// The task without its course, for the one place too narrow for both.
    private var shortWork: String {
        guard let course = item.course else { return item.title }
        for separator in [" - ", ": "] where item.title.hasPrefix(course + separator) {
            return String(item.title.dropFirst(course.count + separator.count))
        }
        return item.title
    }

    private var whenText: String {
        NotificationScheduler.shortWhen(due: item.due, allDay: item.allDay,
                                        timeZone: .current, now: now)
    }

    /// Red for late, accent for today, grey for everything further out.
    ///
    /// Grey for today was the mistake: it is the one date on the list you are
    /// being asked to do something about, and it read as no more urgent than
    /// something three weeks away. TickTick puts today in the accent colour for
    /// exactly this reason, and keeps red for the dates you have already missed
    /// so that being late still looks different from being due.
    private var whenColor: Color {
        if item.done { return .secondary }
        let offset = NotificationScheduler.dayOffset(due: item.due,
                                                     timeZone: .current, now: now)
        if offset < 0 || item.due < now { return .red }
        if offset == 0 { return .accentColor }
        return .secondary
    }

    private var boxSize: CGFloat { (small ? 14 : 16) * scale }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            // The whole point. A tap ticks the task in place, or back off it -
            // no app, no round trip.
            //
            // "app" rather than "square": a rounded outline, which is the box
            // every checklist on the platform draws, and a symbol rather than a
            // drawn shape so it still sits on the text's baseline. Grey in every
            // state - TickTick colours this box by priority, and Rung has none,
            // so a coloured one here was just the tag colour shouting.
            if showBox {
                Button(intent: ToggleTaskIntent(uid: item.id)) {
                    Image(systemName: item.done ? "app.fill" : "app")
                        .font(.system(size: boxSize, weight: .light))
                        .foregroundStyle(.secondary)
                        .overlay {
                            if item.done {
                                Image(systemName: "checkmark")
                                    .font(.system(size: boxSize * 0.5, weight: .bold))
                                    .foregroundStyle(.background)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(WidgetAction.spokenAction(title: item.title, done: item.done)))
            }

            if small {
                // 158pt wide, less 32pt of margins, less the box: a title and a
                // date side by side leaves about 40pt for the title, which
                // truncates every real one. Stack them instead.
                //
                // And the wide line goes to the WORK, not the whole title.
                // With the course restored, every row here read "ASTROLAB 5P..."
                // - three truncated course codes and not one word of what was
                // due. The course rides with the date underneath instead, so
                // it is still there and the task is finally legible.
                VStack(alignment: .leading, spacing: 1) {
                    Text(shortWork)
                        .font(.system(size: 12.5 * scale))
                        .foregroundStyle(item.done ? .secondary : .primary)
                        .strikethrough(item.done, color: .secondary)
                        .lineLimit(1)
                    HStack(spacing: 4) {
                        // The date wins the width. Left to share it evenly both
                        // halves truncated - "Yesterd... ASTRO..." - and a date
                        // cut in half is worse than no course at all.
                        Text(whenText)
                            .font(.system(size: 10 * scale))
                            .foregroundStyle(whenColor)
                            .lineLimit(1)
                            .layoutPriority(1)
                        if let course = item.course {
                            Text(course)
                                .font(.system(size: 9.5 * scale))
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                    }
                }
                Spacer(minLength: 0)
            } else {
                title.font(.system(size: 14 * scale))

                Spacer(minLength: 6)

                Text(whenText)
                    .font(.system(size: 12 * scale))
                    .foregroundStyle(whenColor)
                    .lineLimit(1)
                    .layoutPriority(1)
            }
        }
    }

    private var title: some View {
        Text(item.title)
            .foregroundStyle(item.done ? .secondary : .primary)
            .strikethrough(item.done, color: .secondary)
            .lineLimit(1)
    }
}
