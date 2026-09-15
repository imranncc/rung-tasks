import SwiftUI
import SwiftData

/// Everything a deadline is, before it belongs to a task.
///
/// The add sheet has no `TaskItem` yet - it is building one - and the detail
/// view has one already. A picker written against `TaskItem` therefore could
/// not serve both, which is how the app ended up with a proper picker on the
/// detail screen and a bare month grid on the add sheet. This is the shape
/// both of them can edit.
struct DueDraft: Equatable {
    var date: Date?
    var isAllDay = false
    /// The ladder's display NAME, which is the canonical form of `ladderID`.
    /// A ladder he built himself has no id, so the name is the only thing both
    /// kinds can be identified by.
    var ladderID: String?
    /// Carried alongside the name so `apply` needs no store lookup - a draft is
    /// a plain struct and has no context to look anything up in.
    var ladderMinutes: [Int] = []
    var repeatRule: RepeatRule = .never
    var awaitsSchedule = false
    var scheduleAskDays = 7

    /// The instant the task is actually filed at. An all-day task still needs
    /// one to hang its reminders off, and 23:59 is what "that day" means for
    /// anything you have to hand in.
    func resolvedDate(in zone: TimeZone = .current) -> Date? {
        guard let date else { return nil }
        guard isAllDay else { return date }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return cal.date(bySettingHour: 23, minute: 59, second: 0, of: date) ?? date
    }

    var ladder: Ladder? { Ladder.named(ladderID) }

    /// What the chosen ladder will actually fire at, whether it is one of the
    /// five or one he made.
    var summary: String {
        ladderMinutes.sorted(by: >)
            .map { Trigger(minutesBefore: $0).shortLabel }
            .joined(separator: " · ")
    }

    static func from(_ task: TaskItem) -> DueDraft {
        DueDraft(date: task.dueDate,
                 isAllDay: task.isAllDay,
                 ladderID: task.ladderID,
                 ladderMinutes: task.reminderMinutes,
                 repeatRule: task.repeatRule,
                 awaitsSchedule: task.awaitsSchedule,
                 scheduleAskDays: task.scheduleAskDays)
    }

    /// `includingReminders` is false when the full `ReminderEditor` and
    /// `RepeatEditor` were on screen: those write to the task as you go, so
    /// applying the draft's copy afterwards would throw away a custom ladder
    /// the moment Done was pressed.
    func apply(to task: TaskItem, includingReminders: Bool = true) {
        task.dueDate = resolvedDate(in: task.timeZone)
        task.isAllDay = isAllDay
        task.awaitsSchedule = awaitsSchedule
        task.scheduleAskDays = scheduleAskDays
        if includingReminders {
            task.repeatRule = repeatRule
            // Set together, in this order: assigning triggers re-derives
            // ladderID from the offsets, which would drop a custom ladder's
            // name on the floor.
            task.reminderMinutes = ladderMinutes.sorted(by: >)
            task.ladderID = ladderMinutes.isEmpty ? nil : ladderID
        }
        // Setting a real time answers the question the app was going to ask,
        // so it stops asking.
        if !isAllDay, date != nil { task.awaitsSchedule = false }
    }
}

/// The one date picker. Used by the add sheet and by the task detail view, so
/// there is no second one to drift.
///
/// Built from the system's own controls rather than a hand-drawn calendar, so
/// it sits inside iOS instead of looking like a widget from another app. The
/// quick-date icon row TickTick puts above its grid - sun, sunrise, calendar,
/// moon - is deliberately absent: he asked for it gone. A calendar, a time he
/// can set to the minute, and the two things that actually differ per task.
struct DueEditor: View {
    @Binding var draft: DueDraft
    /// Shown by the detail view, which has somewhere to go afterwards. The add
    /// sheet hides it: a task being created has nothing to clear yet.
    var showsClear = true
    /// The detail view has a real task, so it can offer the full reminder and
    /// repeat editors - custom ladders, any number of offsets. The add sheet
    /// has no task yet and gets the five presets as menus, which is the right
    /// trade for a surface whose whole point is being fast.
    var task: TaskItem?

    /// The grid needs a concrete date even when the task has none, or there is
    /// nothing to show a selection on.
    @State private var working = Date()

    /// From the store, not the hard-coded five - otherwise a ladder he built
    /// himself exists in the app but cannot be chosen on the surface most
    /// tasks are created from.
    @Query(sort: \LadderPreset.sortIndex) private var ladders: [LadderPreset]

    /// Choosing a ladder has to bring its offsets with it, or the draft knows
    /// the name of something it cannot fire.
    private var ladderBinding: Binding<String?> {
        Binding(get: { draft.ladderID }, set: { name in
            draft.ladderID = name
            draft.ladderMinutes = ladders.first { $0.name == name }?.minutes ?? []
        })
    }

    var body: some View {
        Form {
            Section {
                DatePicker("Due", selection: $working, displayedComponents: [.date])
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .onChange(of: working) { _, new in draft.date = new }
            }

            Section {
                // A date with no time is its own thing, not a deadline that
                // happens to fall at 23:59. Saying so here is what keeps the
                // row reading as a day instead of inventing a moment.
                Toggle("All day", isOn: $draft.isAllDay)
                if !draft.isAllDay {
                    // Minute-level, because "essentially never other times"
                    // still means the times he does use are exact ones.
                    DatePicker("Time", selection: $working,
                               displayedComponents: .hourAndMinute)
                }

                if let task {
                    NavigationLink {
                        ReminderEditor(task: task)
                    } label: {
                        LabeledContent {
                            Text(task.triggers.isEmpty ? "None" : "\(task.triggers.count)")
                                .foregroundStyle(.secondary)
                        } label: {
                            Label("Reminders", systemImage: "bell")
                        }
                    }

                    NavigationLink {
                        RepeatEditor(task: task)
                    } label: {
                        LabeledContent {
                            Text(task.repeatRule.label).foregroundStyle(.secondary)
                        } label: {
                            Label("Repeat", systemImage: "repeat")
                        }
                    }
                } else {
                    // The ladder as a menu rather than five stacked rows.
                    // Stacking them printed the same offsets on every task; a
                    // menu says which one is on and gets out of the way.
                    Picker(selection: ladderBinding) {
                        Text("None").tag(String?.none)
                        ForEach(ladders) { ladder in
                            Text(ladder.name).tag(String?.some(ladder.name))
                        }
                    } label: {
                        Label("Reminders", systemImage: "bell")
                    }
                    .pickerStyle(.menu)

                    Picker(selection: $draft.repeatRule) {
                        ForEach(RepeatRule.presets, id: \.raw) { rule in
                            Text(rule.label).tag(rule)
                        }
                    } label: {
                        Label("Repeat", systemImage: "repeat")
                    }
                    .pickerStyle(.menu)
                }
            } footer: {
                if let task {
                    if !task.triggers.isEmpty {
                        Text(task.triggers.map(\.shortLabel).joined(separator: " · ") + " before due")
                            .monospacedDigit()
                    }
                } else if !draft.ladderMinutes.isEmpty {
                    Text(draft.summary + " before due").monospacedDigit()
                } else {
                    Text("No reminders. The deadline will sit in the list and say nothing.")
                }
            }

            Section {
                Toggle("Ask me to fill this in", isOn: $draft.awaitsSchedule)
                if draft.awaitsSchedule {
                    Picker("Ask", selection: $draft.scheduleAskDays) {
                        ForEach([1, 3, 7, 14, 21, 30], id: \.self) { d in
                            Text(d == 1 ? "1 day before" : "\(d) days before").tag(d)
                        }
                    }
                }
            } header: {
                Text("Waiting on a time")
            } footer: {
                if draft.awaitsSchedule {
                    Text(draft.date == nil
                         ? "No date yet, so this asks every \(draft.scheduleAskDays) days at 9am until one is set."
                         : "Asks at 9am, \(draft.scheduleAskDays) days before, until a time is set.")
                } else {
                    Text("For something with a day but no announced time yet.")
                }
            }

            if showsClear, draft.date != nil {
                Section {
                    Button("Clear date", role: .destructive) {
                        draft.date = nil
                        draft.ladderID = nil
                        draft.ladderMinutes = []
                        draft.isAllDay = false
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                }
            }
        }
        .onAppear {
            working = draft.date
                ?? Calendar.current.date(bySettingHour: 23, minute: 59, second: 0, of: .now)
                ?? .now
            // Opening the picker is itself a statement that there is a date.
            if draft.date == nil { draft.date = working }
        }
    }
}

/// The detail view's wrapper: load the task into a draft, edit, write back on
/// Done so Cancel really cancels.
struct DueDateSheet: View {
    @Bindable var task: TaskItem
    var onCommit: () -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var draft = DueDraft()

    var body: some View {
        NavigationStack {
            DueEditor(draft: $draft, task: task)
                .navigationTitle("Due Date")
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") {
                            draft.apply(to: task, includingReminders: false)
                            onCommit(); dismiss()
                        }
                        .fontWeight(.semibold)
                    }
                }
        }
        #if os(iOS)
        .presentationDetents([.large])
        #else
        .frame(minWidth: 380, minHeight: 560)
        #endif
        .onAppear { draft = .from(task) }
    }
}
