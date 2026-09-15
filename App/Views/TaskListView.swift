import SwiftUI
import SwiftData
import Combine

struct TaskListView: View {
    let selection: Selection?
    @Binding var selectedTask: TaskItem?

    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase

    // Animated, so a row that changes section - pushed to tomorrow, edited in
    // the detail view, arriving from the other device - slides to its new
    // place instead of blinking out of one spot and into another.
    @Query(sort: [SortDescriptor(\TaskItem.dueDate, order: .forward)],
           animation: .snappy(duration: 0.3))
    private var allTasks: [TaskItem]
    @Query(sort: \Board.sortIndex) private var boards: [Board]
    @Query(sort: \Tag.sortIndex) private var tags: [Tag]

    @State private var query = ""

    /// The day the list is currently drawn against.
    ///
    /// A window left open overnight kept yesterday's answer: tasks due
    /// yesterday sat under a heading that said "Today", because nothing tells
    /// SwiftUI that the clock moved. Re-reading this at midnight is what
    /// re-renders the groups.
    @State private var dayAnchor = Calendar.current.startOfDay(for: .now)

    /// Ticked in the last few seconds. They stay on screen, struck through, so
    /// a mis-tap costs one tap back instead of a hunt through Completed.
    @State private var justDone: Set<String> = []
    /// Which day sections are folded away. TickTick's headings collapse, and a
    /// term view with a heavy week in it is unreadable without that.
    @State private var collapsed: Set<String> = []

    // The gutter has to be smaller on the Mac.
    //
    // The list column there is about 280-330pt against the phone's 440, so the
    // 16pt gutter plus 16pt of inner padding that reads as generous on iOS ate
    // a third of the title: every row came out as "Avenue Quiz 1: Safe...".
    // Same shape, less of it.
    #if os(macOS)
    private let gutter: CGFloat = 8
    private let rowInset: CGFloat = 18
    #else
    private let gutter: CGFloat = 16
    private let rowInset: CGFloat = 32
    #endif

    private var searching: Bool {
        !query.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var tasks: [TaskItem] {
        // Completed sorts by when it was finished; everything else by when it
        // is due, with the undated after the dated.
        selection == .completed ? rawTasks : ordered(rawTasks)
    }

    /// Dated first, in date order, then the undated.
    ///
    /// `@Query(sort: \.dueDate)` cannot express this: SQL sorts NULL first in
    /// an ascending sort, so every task without a date floated to the top of
    /// every list and the next real deadline began halfway down. TickTick puts
    /// them at the bottom, which is also the only order that makes the top of
    /// the list mean anything.
    private func ordered(_ list: [TaskItem]) -> [TaskItem] {
        list.sorted { a, b in
            switch (a.dueDate, b.dueDate) {
            case let (x?, y?):
                if x != y { return x < y }
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): break
            }
            return a.title.localizedStandardCompare(b.title) == .orderedAscending
        }
    }

    private var rawTasks: [TaskItem] {
        if searching {
            // Deliberately not scoped to the list you happen to be standing in:
            // you search precisely because you do not know where a thing is.
            let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
            return allTasks.filter {
                $0.title.lowercased().contains(needle) || $0.notes.lowercased().contains(needle)
            }
        }
        let cal = Calendar.current
        switch selection {
        case .none:
            return []
        case .today:
            // Overdue belongs here. Filtering to strictly today is how the one
            // thing you have already missed becomes the one thing the app never
            // shows you.
            let end = cal.date(bySettingHour: 23, minute: 59, second: 59, of: .now) ?? .now
            return allTasks.filter { live($0) && ($0.dueDate.map { $0 <= end } ?? false) }
        case .next7:
            // To the end of the seventh day, not to this hour seven days out.
            // A deadline at 11:30 pm on day seven is still inside the week,
            // and a rolling 168 hours quietly drops it.
            let seventh = cal.date(byAdding: .day, value: 7, to: .now) ?? .now
            let end = cal.date(bySettingHour: 23, minute: 59, second: 59,
                               of: seventh) ?? seventh
            return allTasks.filter { live($0) && ($0.dueDate.map { $0 <= end } ?? false) }
        case .all:
            // Every open task, including the ones with no date. Today and Next
            // 7 Days both require a due date, and a list only shows what was
            // filed into it, so without this a task with no date is reachable
            // only by remembering which list it is in - which is precisely what
            // a task app is supposed to remember for you.
            return allTasks.filter { live($0) }
        case .board(let name):
            let inbox = boards.first { $0.name == name }?.isInbox ?? false
            return allTasks.filter {
                guard live($0) else { return false }
                // A task with no list at all is exactly what an inbox is for.
                // Matching the name alone hid those from every list view.
                if $0.board == nil { return inbox }
                return $0.board?.name == name
            }
        case .tag(let name):
            return allTasks.filter { live($0) && ($0.tags ?? []).contains { $0.name == name } }
        case .completed:
            return allTasks.filter(\.isCompleted)
                .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
        }
    }

    /// Still open, or ticked so recently that whipping it off screen would feel
    /// like the app swallowed it.
    private func live(_ task: TaskItem) -> Bool {
        !task.isCompleted || justDone.contains(task.uid)
    }

    // MARK: Grouping

    private struct DayGroup: Identifiable {
        let id: String
        let title: String
        let tasks: [TaskItem]
        /// Inside a single day the heading already carries the date, so the rows
        /// show the clock time instead of repeating it.
        var showsTime = false
    }

    /// Only the date-driven views group. A course list is already one subject;
    /// splitting it by day would be noise.
    private var groups: [DayGroup] {
        guard !searching,
              selection == .today || selection == .next7 || selection == .all else {
            return [DayGroup(id: "all", title: "", tasks: tasks)]
        }
        let cal = Calendar.current
        let today = dayAnchor
        var out: [DayGroup] = []

        let overdue = tasks.filter { ($0.dueDate ?? .distantFuture) < today }
        if !overdue.isEmpty {
            out.append(DayGroup(id: "overdue", title: "Overdue", tasks: overdue))
        }
        // Undated tasks used to fall into today's bucket through the `?? today`
        // below, which put a thing with no date under a heading that claimed it
        // had one. They get their own group, at the end.
        let undated = tasks.filter { $0.dueDate == nil }
        let skip = Set(overdue.map(\.uid)).union(undated.map(\.uid))
        let rest = tasks.filter { !skip.contains($0.uid) }
        let byDay = Dictionary(grouping: rest) { cal.startOfDay(for: $0.dueDate ?? today) }
        for day in byDay.keys.sorted() {
            out.append(DayGroup(id: "\(day.timeIntervalSince1970)",
                                title: heading(day),
                                tasks: byDay[day] ?? [],
                                showsTime: true))
        }
        if !undated.isEmpty {
            out.append(DayGroup(id: "undated", title: "No date yet", tasks: undated))
        }
        return out
    }

    private func heading(_ day: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(day) { return "Today" }
        if cal.isDateInTomorrow(day) { return "Tomorrow" }
        return day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
    }

    // MARK: Body

    var body: some View {
        VStack(spacing: 0) {
            if tasks.isEmpty {
                emptyState
            } else {
                ScrollViewReader { proxy in
                List(selection: $selectedTask) {
                    ForEach(groups) { group in
                        #if os(iOS)
                        // iOS: one real Section per day, drawn by insetGrouped.
                        //
                        // The card used to be faked: each row painted its own
                        // slice of a rounded rectangle, rounding its corners by
                        // its index. When a row left, its neighbour's corners
                        // were recomputed and snapped, the card jumped in
                        // height with no animation, and the rows below lurched
                        // up. A system Section owns its own shape, so a row
                        // leaving is the same collapse-and-slide TickTick does.
                        // insetGrouped headers do not pin, which was the reason
                        // the heading was ever a row.
                        Section {
                            if !collapsed.contains(group.id) {
                                ForEach(group.tasks) { task in
                                    row(task, showTime: group.showsTime)
                                        .listRowBackground(Surfaces.card)
                                        .listRowInsets(EdgeInsets(top: 0, leading: 14,
                                                                  bottom: 0, trailing: 14))
                                        .listRowSeparator(.hidden)
                                }
                                .onDelete { remove($0, from: group.tasks) }
                            }
                        } header: {
                            if !group.title.isEmpty {
                                heading(group)
                                    .textCase(nil)
                                    .padding(.horizontal, -4)
                            }
                        }
                        #else
                        if !group.title.isEmpty {
                            heading(group)
                                .listRowBackground(Color.clear)
                                .listRowInsets(EdgeInsets(top: 16, leading: rowInset,
                                                          bottom: 6, trailing: rowInset))
                                .listRowSeparator(.hidden)
                                .selectionDisabled()
                        }
                        if !collapsed.contains(group.id) {
                            ForEach(Array(group.tasks.enumerated()), id: \.element.id) { i, task in
                                row(task, showTime: group.showsTime)
                                    // One card per section, faked per row: macOS
                                    // has no insetGrouped style.
                                    .listRowBackground(
                                        UnevenRoundedRectangle(
                                            topLeadingRadius: i == 0 ? 12 : 0,
                                            bottomLeadingRadius: i == group.tasks.count - 1 ? 12 : 0,
                                            bottomTrailingRadius: i == group.tasks.count - 1 ? 12 : 0,
                                            topTrailingRadius: i == 0 ? 12 : 0,
                                            style: .continuous)
                                        .fill(Surfaces.card)
                                        .padding(.horizontal, gutter)
                                    )
                                    .listRowInsets(EdgeInsets(top: 0, leading: rowInset,
                                                              bottom: 0, trailing: rowInset - 2))
                                    .listRowSeparator(.hidden)
                            }
                            .onDelete { remove($0, from: group.tasks) }
                        }
                        #endif
                    }
                }
                #if os(iOS)
                .listStyle(.insetGrouped)
                .listSectionSpacing(14)
                #else
                .listStyle(.inset)
                #endif
                .scrollContentBackground(.hidden)
                .background(Surfaces.page)
                #if DEBUG
                // `simctl launch … -scrollToLast`. Proving the last row clears the
                // floating search bar needs the list scrolled to its end, and the
                // simulator takes no gestures from here.
                .task {
                    guard ProcessInfo.processInfo.arguments.contains("-scrollToLast") else { return }
                    guard let last = groups.last?.tasks.last else { return }
                    try? await Task.sleep(for: .milliseconds(600))
                    withAnimation(.none) { proxy.scrollTo(last.id, anchor: .bottom) }
                }
                #endif
                #if os(iOS)
                // The search field floats over the bottom of the screen, and
                // `.searchable` is attached to the VStack rather than to this
                // List, so the system does not inset the rows for it: scrolled
                // to the end, the last task sat underneath the bar and could
                // not be tapped. Reserve the height explicitly.
                .contentMargins(.bottom, 76, for: .scrollContent)
                #endif
                }
            }
        }
        .navigationTitle(titleText)
        .searchable(text: $query, prompt: "Search tasks")
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { now in
            let start = Calendar.current.startOfDay(for: now)
            if start != dayAnchor { dayAnchor = start }
        }
    }



    @ViewBuilder
    private var emptyState: some View {
        if searching {
            ContentUnavailableView.search(text: query)
        } else {
            ContentUnavailableView(
                selection == .completed ? "Nothing completed yet" : "No tasks here",
                systemImage: selection == .completed ? "checkmark.circle" : "tray",
                description: Text(selection == .completed
                                  ? "Finished tasks land here."
                                  : "Tap the plus to add one."))
        }
    }

    /// The day heading: its name, how much is in it, and a chevron that folds
    /// it away. TickTick puts the size of the day beside its name, which is how
    /// you tell a heavy Thursday from a light one without counting rows.
    private func heading(_ group: DayGroup) -> some View {
        let folded = collapsed.contains(group.id)
        return Button {
            withAnimation(.snappy(duration: 0.2)) {
                if folded { collapsed.remove(group.id) } else { collapsed.insert(group.id) }
            }
        } label: {
            HStack(spacing: 6) {
                Text(group.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text("\(group.tasks.count)")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer(minLength: 0)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(folded ? -90 : 0))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func row(_ task: TaskItem, showTime: Bool = false) -> some View {
        TaskRow(task: task, overdue: isOverdue(task),
                showCourse: searching, showTime: showTime) { toggle(task) }
            .tag(task)
            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                Button { toggle(task) } label: {
                    Label(task.isCompleted ? "Undo" : "Done",
                          systemImage: task.isCompleted ? "arrow.uturn.backward" : "checkmark")
                }
                .tint(task.isCompleted ? .gray : .green)
            }
            .swipeActions(edge: .trailing) {
                Button(role: .destructive) { drop(task) } label: {
                    Label("Delete", systemImage: "trash")
                }
                if task.dueDate != nil && !task.isCompleted {
                    Button { push(task) } label: {
                        Label("Tomorrow", systemImage: "calendar")
                    }
                    .tint(.orange)
                }
            }
    }

    private var titleText: String {
        if searching { return "Search" }
        switch selection {
        case .today: return "Today"
        case .next7: return "Next 7 Days"
        case .all: return "All"
        case .board(let n): return n
        case .tag(let n): return n
        case .completed: return "Completed"
        case .none: return "Rung"
        }
    }

    private func isOverdue(_ task: TaskItem) -> Bool {
        guard let due = task.dueDate, !task.isCompleted else { return false }
        return due < .now
    }

    // MARK: Acting on a row

    private func toggle(_ task: TaskItem) {
        // The tick itself animates in place: box fills, title strikes through.
        withAnimation(.snappy(duration: 0.2)) {
            if task.isCompleted {
                task.isCompleted = false
                task.completedAt = nil
                justDone.remove(task.uid)
            } else if !task.completeOrRecur() {
                justDone.insert(task.uid)
            }
        }
        if task.isCompleted { linger(task) }
        try? context.save()
        Task { await NotificationScheduler.shared.refresh(context: context) }
    }

    /// How long a ticked row stays, checked and struck through, before the
    /// section closes over it. It was four seconds, which read as the tap not
    /// having worked. Long enough to see it land and catch a mis-tap.
    static let linger: Duration = .milliseconds(700)

    private func linger(_ task: TaskItem) {
        let uid = task.uid
        Task { @MainActor in
            try? await Task.sleep(for: Self.linger)
            // Only if it is still ticked: undone inside the window, it stays.
            guard justDone.contains(uid) else { return }
            withAnimation(.easeInOut(duration: 0.3)) {
                _ = justDone.remove(uid)
            }
        }
    }

    /// The commonest edit there is, and it should not need the detail sheet.
    private func push(_ task: TaskItem) {
        guard let due = task.dueDate else { return }
        withAnimation(.snappy(duration: 0.3)) {
            task.dueDate = Calendar.current.date(byAdding: .day, value: 1, to: due)
        }
        task.modifiedAt = .now
        try? context.save()
        Task { await NotificationScheduler.shared.refresh(context: context) }
    }

    private func drop(_ task: TaskItem) {
        if selectedTask == task { selectedTask = nil }
        context.delete(task)
        try? context.save()
        Task { await NotificationScheduler.shared.refresh(context: context) }
    }

    private func remove(_ idx: IndexSet, from rows: [TaskItem]) {
        for i in idx where rows.indices.contains(i) { drop(rows[i]) }
    }

    // MARK: Adding

    /// New tasks must land somewhere you can still see them. Added from a list,
    /// they go to that list; from Today or Next 7 Days they get a date, because
    /// those views filter on one and a dateless task would vanish on creation.
}

struct TaskRow: View {
    @Bindable var task: TaskItem
    var overdue: Bool = false
    /// Search results come from anywhere, so they say which course they are from.
    var showCourse: Bool = false
    /// True inside a day section, where the date is already the heading.
    var showTime: Bool = false
    var onToggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            // A rounded SQUARE, not a circle.
            //
            // TickTick's box is a square with soft corners and it is the shape
            // the eye uses to find the tap target down the left edge of the
            // list. A circle reads as a radio button - one of these, pick one -
            // where a square reads as a checklist. Grey in every state: TickTick
            // tints its box by priority and Rung has no priorities, so a
            // coloured box here was only ever the tag colour shouting.
            Button(action: onToggle) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(lineWidth: 1.6)
                        .frame(width: 21, height: 21)
                        // Grey whether it is late or not. Tinting the box red
                        // for overdue was exactly the mistake the decision
                        // against a coloured box was written to prevent: the
                        // date already says late, in red, and a second red
                        // object on the row makes the one you act on harder to
                        // find rather than easier.
                        .foregroundStyle(task.isCompleted ? AnyShapeStyle(.quaternary)
                                         : AnyShapeStyle(.tertiary))
                    if task.isCompleted {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(.quaternary)
                            .frame(width: 21, height: 21)
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                }
                .contentShape(Rectangle())
                .frame(width: 30, height: 30)
            }
            .buttonStyle(.plain)

            // Title over subtitle, the way TickTick stacks them.
            //
            // The date used to sit right-aligned on the title's own line, which
            // cost the title the width it needed - a two-line wrap on rows that
            // would otherwise have fitted - and put the least important thing on
            // the row at the end of the longest line. Underneath, in grey, it is
            // read when it is wanted and ignored when it is not.
            VStack(alignment: .leading, spacing: 3) {
                Text(task.title)
                    .foregroundStyle(task.isCompleted ? .secondary : .primary)
                    .strikethrough(task.isCompleted, color: .secondary)
                    .lineLimit(2)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(subtitleColor)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 6)

            if task.priority >= 5 && !task.isCompleted {
                Image(systemName: "flag.fill").font(.caption2).foregroundStyle(.red)
            }
            waitingMark
            if let first = (task.tags ?? []).first {
                Circle().fill(Color(hex: first.colorHex)).frame(width: 7, height: 7)
            }
        }
        .padding(.vertical, 9)
    }

    /// The second line: when it is due, and which course it belongs to when the
    /// list itself does not already say.
    private var subtitle: String? {
        var parts: [String] = []
        if let due = task.dueDate {
            // Inside a day group the heading already says the date, so a row
            // there shows the clock or nothing at all. It used to fall back to
            // printing the date again, which put "Sep 24" on every row sitting
            // under a heading that read "Thursday, Sep 24".
            if showTime {
                if task.showsClock, let clock = TaskRow.clock(due) { parts.append(clock) }
            } else {
                parts.append(NotificationScheduler.shortWhen(
                    due: due, allDay: task.isAllDay,
                    timeZone: task.timeZone, now: .now))
            }
        }
        if showCourse, let course = (task.tags ?? []).first?.name { parts.append(course) }
        return parts.isEmpty ? nil : parts.joined(separator: "  ")
    }

    /// Red for overdue, accent for today, grey beyond. Grey for today was the
    /// mistake: it is the one date being asked about and it read as calmly as
    /// something three weeks out.
    private var subtitleColor: AnyShapeStyle {
        guard let due = task.dueDate, !task.isCompleted else { return AnyShapeStyle(.tertiary) }
        if overdue { return AnyShapeStyle(Color.red) }
        return Calendar.current.isDateInToday(due)
            ? AnyShapeStyle(Color.accentColor)
            : AnyShapeStyle(.secondary)
    }

    /// A row still waiting on its date or time says so, quietly, rather than
    /// looking identical to one that is properly scheduled.
    @ViewBuilder
    var waitingMark: some View {
        if task.missingPiece != .nothing {
            Image(systemName: "questionmark.circle")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .help(task.missingPiece == .date ? "Waiting on a date" : "Waiting on a time")
        }
    }

    /// End of day is how "just today, no particular time" is stored, and
    /// printing 11:59 PM against every one of those is noise.
    static func clock(_ due: Date) -> String? {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: due)
        if parts.hour == 23 && parts.minute == 59 { return nil }
        return due.formatted(.dateTime.hour().minute())
    }
}
