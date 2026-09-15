import SwiftUI
import SwiftData

/// Pick the reminders for one task. Pushed inside the due-date sheet, so it gets
/// a real navigation bar and back button instead of stacking sheets.
struct ReminderEditor: View {
    @Bindable var task: TaskItem
    @Environment(\.modelContext) private var context
    @Query(sort: \LadderPreset.sortIndex) private var ladders: [LadderPreset]
    @AppStorage("recentTriggers") private var recentsRaw = ""

    @State private var showingCustom = false
    @State private var customValue = 1
    @State private var customUnit = Unit.hours

    enum Unit: String, CaseIterable, Identifiable {
        case minutes, hours, days
        var id: String { rawValue }
        var multiplier: Int { switch self { case .minutes: 1; case .hours: 60; case .days: 1440 } }
    }

    private var recents: [Trigger] {
        recentsRaw.split(separator: ",")
            .compactMap { Int($0).map(Trigger.init(minutesBefore:)) }
            .filter { !Trigger.presets.contains($0) }
    }

    var body: some View {
        List {
            Section {
                NavigationLink {
                    LadderPicker(task: task)
                } label: {
                    LabeledContent {
                        Text(task.ladderID ?? "Custom").foregroundStyle(.secondary)
                    } label: {
                        Label("Ladder", systemImage: "square.stack.3d.up")
                    }
                }
            } footer: {
                Text("A ladder sets all the reminders at once.")
            }

            Section {
                ForEach(Trigger.presets, id: \.minutesBefore) { row($0) }
            } header: {
                Text(task.triggers.isEmpty ? "None selected" : "\(task.triggers.count) selected")
            }

            if !recents.isEmpty {
                Section("Recents") {
                    ForEach(recents, id: \.minutesBefore) { row($0) }
                }
            }

            Section {
                Button {
                    showingCustom = true
                } label: {
                    Label("Custom reminder", systemImage: "plus.circle")
                }
            }
        }
        .navigationTitle("Reminders")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .sheet(isPresented: $showingCustom) { customSheet }
    }

    private func row(_ trigger: Trigger) -> some View {
        let on = task.triggers.contains(trigger)
        return Button {
            toggle(trigger)
        } label: {
            HStack {
                Text(trigger.label).foregroundStyle(.primary)
                Spacer()
                if on {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.accentColor)
                        .fontWeight(.semibold)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var customSheet: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper(value: $customValue, in: 1...999) {
                        HStack {
                            Text("\(customValue)").monospacedDigit().fontWeight(.medium)
                            Text(customUnit.rawValue).foregroundStyle(.secondary)
                        }
                    }
                    Picker("Unit", selection: $customUnit) {
                        ForEach(Unit.allCases) { Text($0.rawValue.capitalized).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } footer: {
                    Text("Fires \(Trigger(minutesBefore: customValue * customUnit.multiplier).label.lowercased()).")
                }
            }
            .navigationTitle("Custom Reminder")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showingCustom = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let t = Trigger(minutesBefore: customValue * customUnit.multiplier)
                        toggle(t, forceOn: true)
                        remember(t)
                        showingCustom = false
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.height(280)])
    }

    private func toggle(_ trigger: Trigger, forceOn: Bool = false) {
        var set = task.triggers
        if let i = set.firstIndex(of: trigger), !forceOn {
            set.remove(at: i)
        } else if !set.contains(trigger) {
            set.append(trigger)
        }
        task.triggers = set
    }

    private func remember(_ trigger: Trigger) {
        var list = recentsRaw.split(separator: ",").compactMap { Int($0) }
        list.removeAll { $0 == trigger.minutesBefore }
        list.insert(trigger.minutesBefore, at: 0)
        recentsRaw = list.prefix(6).map(String.init).joined(separator: ",")
    }
}

/// The ladder menu: scrolls, applies on tap, and lets you build your own.
struct LadderPicker: View {
    @Bindable var task: TaskItem
    @Environment(\.modelContext) private var context
    @Query(sort: \LadderPreset.sortIndex) private var presets: [LadderPreset]
    @State private var building = false

    var body: some View {
        List {
            ForEach(presets) { preset in
                Button {
                    task.apply(preset)
                    try? context.save()
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(preset.name).foregroundStyle(.primary)
                            Text(preset.summary)
                                .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                        }
                        Spacer()
                        // Tolerates the old id form too, so a store that has
                        // not been through Reconcile yet still shows a tick.
                        if task.ladderID == preset.name
                            || Ladder.named(task.ladderID)?.name == preset.name {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Color.accentColor).fontWeight(.semibold)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .onDelete { idx in
                for i in idx where !presets[i].isBuiltIn { context.delete(presets[i]) }
                try? context.save()
            }
        }
        .navigationTitle("Ladders")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { building = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $building) { LadderBuilder() }
    }
}

struct LadderBuilder: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var presets: [LadderPreset]

    @State private var name = ""
    @State private var chosen: Set<Int> = []

    private let options: [Int] = [0, 15, 30, 60, 120, 180, 360, 480, 720, 960,
                                  1080, 1440, 1800, 2160, 2880, 4320, 5760, 7200, 10080]

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("", text: $name, prompt: Text("Lab report, Midterm…"))
                }
                Section {
                    ForEach(options, id: \.self) { m in
                        let t = Trigger(minutesBefore: m)
                        Button {
                            if chosen.contains(m) { chosen.remove(m) } else { chosen.insert(m) }
                        } label: {
                            HStack {
                                Text(t.label).foregroundStyle(.primary)
                                Spacer()
                                if chosen.contains(m) {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.accentColor).fontWeight(.semibold)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("Reminders — \(chosen.count) selected")
                } footer: {
                    Text(chosen.isEmpty
                         ? "Pick the offsets this ladder fires at."
                         : chosen.sorted(by: >).map { Trigger(minutesBefore: $0).shortLabel }
                                 .joined(separator: " · "))
                    .monospacedDigit()
                }
            }
            .navigationTitle("New Ladder")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let next = (presets.map(\.sortIndex).max() ?? 0) + 1
                        context.insert(LadderPreset(
                            name: name.trimmingCharacters(in: .whitespaces),
                            minutes: Array(chosen), sortIndex: next))
                        try? context.save()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || chosen.isEmpty)
                }
            }
        }
    }
}
