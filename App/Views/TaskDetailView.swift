import SwiftUI
import SwiftData

struct TaskDetailView: View {
    @Bindable var task: TaskItem
    /// Arrived here by answering a notification that asked for the time.
    var openDateOnAppear = false
    @Environment(\.modelContext) private var context
    @State private var showingDate = false
    @State private var showingGroups = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TextField("", text: $task.title, prompt: Text("Title"), axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.title2.weight(.semibold))
                        .onSubmit(save)

                    TextField("", text: $task.notes, prompt: Text("Write something"), axis: .vertical)
                        .textFieldStyle(.plain)
                        .lineLimit(3...)
                        .onSubmit(save)

                    attributes
                }
                .padding(18)
            }

            Divider()
            footer
        }
        .sheet(isPresented: $showingDate) {
            DueDateSheet(task: task) { save() }
        }
        .sheet(isPresented: $showingGroups) {
            GroupPicker(task: task) { save() }
        }
        .onDisappear(perform: save)
        .task { if openDateOnAppear { showingDate = true } }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 10) {
            Button {
                let recurred = task.completeOrRecur()
                save()
                if recurred { /* stays open, rolled forward */ }
            } label: {
                Image(systemName: task.isCompleted ? "checkmark.square.fill" : "square")
                    .font(.title3)
            }
            .buttonStyle(.plain)

            Divider().frame(height: 16)

            Button { showingDate = true } label: {
                HStack(spacing: 5) {
                    Image(systemName: "calendar")
                    Text(dateChipText)
                }
                .font(.callout)
                .foregroundStyle(task.dueDate == nil ? Color.secondary : Color(hex: "#C6412F"))
            }
            .buttonStyle(.plain)

            Spacer()

            Menu {
                ForEach([0, 1, 3, 5], id: \.self) { p in
                    Button(priorityName(p)) { task.priority = p; save() }
                }
            } label: {
                Image(systemName: task.priority > 0 ? "flag.fill" : "flag")
                    .foregroundStyle(task.priority > 0 ? .orange : .secondary)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .padding(.horizontal, 18)
        .padding(.top, 6)
        .padding(.bottom, 12)
    }

    /// Everything that isn't title or notes, as one compact set of rows.
    /// No struck-through list of instants - just what's set, tappable to change.
    private var attributes: some View {
        VStack(spacing: 0) {
            Button { showingGroups = true } label: {
                attributeRow("folder", "Groups") {
                    if let groups = task.tags, !groups.isEmpty {
                        HStack(spacing: 5) {
                            ForEach(groups.prefix(3)) { g in
                                HStack(spacing: 4) {
                                    Circle().fill(Color(hex: g.colorHex)).frame(width: 6, height: 6)
                                    Text(g.name).font(.caption)
                                }
                                .padding(.horizontal, 7).padding(.vertical, 3)
                                .background(Color(hex: g.colorHex).opacity(0.14), in: Capsule())
                            }
                        }
                    } else {
                        Text("None").foregroundStyle(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)

            Divider().padding(.leading, 40)

            Button { showingDate = true } label: {
                attributeRow("bell", "Reminders") {
                    Text(task.triggers.isEmpty
                         ? "None"
                         : task.triggers.map(\.shortLabel).joined(separator: " · "))
                        .foregroundStyle(task.triggers.isEmpty ? .secondary : .primary)
                        .monospacedDigit()
                        .lineLimit(1)
                }
            }
            .buttonStyle(.plain)

            if task.repeatRule.isRepeating {
                Divider().padding(.leading, 40)
                Button { showingDate = true } label: {
                    attributeRow("repeat", "Repeat") {
                        Text(task.repeatRule.label)
                    }
                }
                .buttonStyle(.plain)
            }

            if let ladder = task.ladderID {
                Divider().padding(.leading, 40)
                attributeRow("square.stack.3d.up", "Ladder") { Text(ladder) }
            }

            // Waiting on a date or a time is a real state of the task, and the
            // detail screen is where you would act on it - but it only showed
            // in the list row, so opening the task told you nothing about why
            // it had no time on it.
            if task.missingPiece != .nothing {
                Divider().padding(.leading, 40)
                Button { showingDate = true } label: {
                    attributeRow("questionmark.circle", waitingTitle) {
                        Text(waitingDetail).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 12))
    }

    private var waitingTitle: String {
        task.missingPiece == .date ? "No date yet" : "No time yet"
    }

    /// Says when the next question lands, so the row is a promise rather than
    /// just a label.
    private var waitingDetail: String {
        let days = max(1, task.scheduleAskDays)
        let every = days == 1 ? "day" : "\(days) days"
        guard let next = task.nextScheduleAsk() else {
            return task.missingPiece == .date ? "Asking every \(every)" : "Asking before it is due"
        }
        let f = DateFormatter()
        f.timeZone = task.timeZone
        f.dateFormat = "d MMM"
        return "Asks \(f.string(from: next))"
    }

    private func attributeRow<V: View>(_ symbol: String, _ title: String,
                                       @ViewBuilder value: () -> V) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 18)
            Text(title).font(.callout)
            Spacer(minLength: 12)
            value().font(.callout)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }

    private var footer: some View {
        HStack {
            Label(task.board?.name ?? "Inbox", systemImage: "tray")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            if task.isCompleted, let done = task.completedAt {
                Text("Completed \(done, format: .dateTime.month(.abbreviated).day())")
                    .font(.caption2).foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
    }

    private var dateChipText: String {
        guard let due = task.dueDate else { return "Set date" }
        let f = DateFormatter()
        f.timeZone = task.timeZone
        f.dateFormat = task.isAllDay ? "MMM d" : "MMM d, h:mm a"
        return f.string(from: due)
    }

    private func priorityName(_ p: Int) -> String {
        switch p { case 5: "High"; case 3: "Medium"; case 1: "Low"; default: "None" }
    }

    private func save() {
        task.modifiedAt = .now
        try? context.save()
        Task { await NotificationScheduler.shared.refresh(context: context) }
    }
}

/// Assign a task to one or more groups - a course, meal prep, whatever you keep
/// together. This is what was missing: groups existed but nothing could join one.
struct GroupPicker: View {
    @Bindable var task: TaskItem
    var onCommit: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Tag.sortIndex) private var groups: [Tag]

    @State private var adding = false

    var body: some View {
        NavigationStack {
            List {
                if groups.isEmpty {
                    ContentUnavailableView("No groups yet",
                                           systemImage: "folder",
                                           description: Text("Make one for each course, "
                                                             + "or anything else you keep together."))
                }
                ForEach(groups) { g in
                    Button {
                        toggle(g)
                    } label: {
                        HStack(spacing: 10) {
                            Circle().fill(Color(hex: g.colorHex)).frame(width: 10, height: 10)
                            Text(g.name).foregroundStyle(.primary)
                            Spacer()
                            if isOn(g) {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.accentColor).fontWeight(.semibold)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle("Groups")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { onCommit(); dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button { adding = true } label: { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $adding) { TagEditor(tag: nil) }
        }
        .presentationDetents([.medium, .large])
    }

    private func isOn(_ g: Tag) -> Bool { (task.tags ?? []).contains { $0.id == g.id } }

    private func toggle(_ g: Tag) {
        var set = task.tags ?? []
        if let i = set.firstIndex(where: { $0.id == g.id }) { set.remove(at: i) } else { set.append(g) }
        task.tags = set
        task.modifiedAt = .now
        try? context.save()
    }
}
