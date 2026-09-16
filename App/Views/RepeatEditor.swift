import SwiftData
import SwiftUI

// The date picker that used to live here is now `DueEditor`, shared with the
// add sheet - see DueEditor.swift. Two pickers meant the add sheet got a bare
// month grid while the detail view got the real one, and a task created from
// the corner button could not be given its reminders without being opened
// again. What is left here is the recurrence editor, which is reached from it.

/// Recurrence. Presets cover almost everything; Custom handles the rest.
struct RepeatEditor: View {
    @Bindable var task: TaskItem
    @Environment(\.modelContext) private var context

    @State private var customCount = 2
    @State private var customUnit = RepeatRule.Unit.week
    @State private var showingCustom = false

    private var isCustom: Bool {
        if case .every = task.repeatRule { return true }
        return false
    }

    var body: some View {
        List {
            Section {
                ForEach(RepeatRule.presets, id: \.raw) { rule in
                    Button {
                        task.repeatRule = rule
                        try? context.save()
                    } label: {
                        HStack {
                            Text(rule.label).foregroundStyle(.primary)
                            Spacer()
                            if task.repeatRule == rule {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.accentColor).fontWeight(.semibold)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            Section {
                Button {
                    showingCustom = true
                } label: {
                    HStack {
                        Text(isCustom ? task.repeatRule.label : "Custom…")
                            .foregroundStyle(isCustom ? Color.primary : Color.accentColor)
                        Spacer()
                        if isCustom {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Color.accentColor).fontWeight(.semibold)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } footer: {
                if task.repeatRule.isRepeating, let due = task.dueDate,
                   let next = task.repeatRule.next(after: due) {
                    Text("Completing it will move it to \(next.formatted(date: .abbreviated, time: .shortened)).")
                } else {
                    Text("A repeating task rolls forward when you complete it, keeping its reminders.")
                }
            }
        }
        .navigationTitle("Repeat")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .sheet(isPresented: $showingCustom) { customSheet }
        .onAppear {
            if case .every(let n, let u) = task.repeatRule { customCount = n; customUnit = u }
        }
    }

    private var customSheet: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper(value: $customCount, in: 1...365) {
                        HStack {
                            Text("Every").foregroundStyle(.secondary)
                            Text("\(customCount)").monospacedDigit().fontWeight(.medium)
                            Text(customCount == 1 ? customUnit.rawValue : customUnit.plural)
                        }
                    }
                    Picker("Unit", selection: $customUnit) {
                        ForEach(RepeatRule.Unit.allCases) { Text($0.plural.capitalized).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .navigationTitle("Custom Repeat")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showingCustom = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Set") {
                        task.repeatRule = .every(customCount, customUnit)
                        try? context.save()
                        showingCustom = false
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.height(260)])
    }
}
