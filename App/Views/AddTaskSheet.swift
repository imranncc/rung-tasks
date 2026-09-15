import SwiftUI
import SwiftData

/// Quick add, the way TickTick does it.
///
/// The old add surface was a grey bar wedged above the list. It worked, but it
/// was in the wrong place twice over: it only existed when the list column was
/// on screen, so the widget's plus had nothing to focus on a phone, and it put
/// a permanent input field above content on a screen whose whole job is the
/// content. TickTick puts a round button in the corner and a sheet over the
/// keyboard, and that is what this is.
///
/// One field, the date pulled out of the words as you type, and a chip that
/// says what it heard. No form: a task you have to fill in a form for is a task
/// you file later, which means never.
struct AddTaskSheet: View {
    /// Where the task lands when the text says nothing about it - the list or
    /// group currently on screen, so adding from Today means due today.
    let board: Board?
    let tag: Tag?
    let impliedDue: Date?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @State private var draft = ""
    @State private var picking = false
    /// Set only when the person opens the date sheet. Until then the date is
    /// whatever the words say, so typing "friday" and typing nothing both do
    /// the obvious thing.
    @State private var picked: DueDraft?
    @FocusState private var focused: Bool

    private var parsed: DateRecognition.Result { DateRecognition.parse(draft) }

    /// What the task will actually be filed at, in the order the person would
    /// expect: what they picked, then what they typed, then where they are.
    private var effectiveDue: Date? {
        if let picked { return picked.resolvedDate() }
        return parsed.date ?? impliedDue
    }

    private var dueLabel: String {
        guard let due = effectiveDue else { return "No date" }
        let cal = Calendar.current
        if cal.isDateInToday(due) { return "Today" }
        if cal.isDateInTomorrow(due) { return "Tomorrow" }
        return due.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    private var canSubmit: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TextField("What would you like to do?", text: $draft, axis: .vertical)
                .font(.system(size: 17))
                .textFieldStyle(.plain)
                .lineLimit(1...4)
                .focused($focused)
                .onSubmit(submit)
                .submitLabel(.done)
                .padding(.horizontal, 20)
                .padding(.top, 22)
                .padding(.bottom, 18)

            HStack(spacing: 10) {
                Button { picking = true } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar")
                        Text(dueLabel)
                    }
                    .font(.system(size: 14, weight: .medium))
                    // The chip earns the accent only once it means something.
                    // Colouring "No date" makes every empty add look like it
                    // has a deadline it does not have.
                    .foregroundStyle(effectiveDue == nil ? Color.secondary : Color.accentColor)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(effectiveDue == nil
                                  ? Color.secondary.opacity(0.12)
                                  : Color.accentColor.opacity(0.12)))
                }
                .buttonStyle(.plain)

                if let name = picked?.ladderID {
                    Text(name)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                #if os(iOS)
                // Speaking the task is the difference between filing it now and
                // meaning to later. The transcript lands in the same field, so
                // the date still gets pulled out of the words.
                MicButton(text: $draft)
                #endif

                Button(action: submit) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(canSubmit ? Color.accentColor : Color.secondary.opacity(0.4))
                }
                .buttonStyle(.plain)
                .disabled(!canSubmit)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 18)
        }
        .background(Surfaces.card)
        #if os(iOS)
        // Detents are iOS-only; on macOS the sheet takes its own size from the
        // frame below, which is why this is not a plain modifier chain.
        .presentationDetents([.height(190)])
        .presentationDragIndicator(.hidden)
        // Without this the detent's own chrome shows grey above and below the
        // content, so the sheet reads as a white card floating in a grey one.
        .presentationBackground(Surfaces.card)
        #else
        .frame(minWidth: 420, minHeight: 170)
        #endif
        .sheet(isPresented: $picking) {
            AddDueSheet(draft: Binding(get: { picked ?? seedDraft() },
                                       set: { picked = $0 }),
                        clear: { picked = nil })
        }
        .onAppear {
            focused = true
            #if DEBUG
            // Rendered like every other screen before it ships.
            if ProcessInfo.processInfo.arguments.contains("-openDue") { picking = true }
            #endif
        }
    }

    /// What the date sheet opens on when it has never been opened: whatever the
    /// words or the list already implied, so it starts where the chip says.
    private func seedDraft() -> DueDraft {
        DueDraft(date: parsed.date ?? impliedDue,
                 ladderID: Ladder.assignment.name,
                 ladderMinutes: Ladder.assignment.triggers.map(\.minutesBefore))
    }

    private func submit() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        // The title loses the date words only when the date actually came from
        // them. Picking a date by hand must not silently edit what was typed.
        let title = picked == nil ? parsed.cleanedTitle : text
        let task = TaskItem(title: title)
        task.board = board
        if let tag { task.tags = [tag] }

        if let picked {
            picked.apply(to: task)
        } else if let due = effectiveDue {
            // Nothing was chosen by hand, so the date came from the words or
            // from the list. Assignment is the ladder four out of five of his
            // tasks use; the detail view is one tap away for the rest.
            task.dueDate = due
            task.apply(.assignment)
        }

        context.insert(task)
        try? context.save()

        draft = ""
        picked = nil
        dismiss()
        Task { await NotificationScheduler.shared.refresh(context: context) }
    }
}

/// The date sheet behind the chip.
///
/// The same `DueEditor` the task detail view uses - calendar, all-day, a time
/// to the minute, the reminder ladder and repeat. It used to be a bare month
/// grid, which meant a task created here could not be given its reminders
/// without opening it again afterwards.
private struct AddDueSheet: View {
    @Binding var draft: DueDraft
    let clear: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            DueEditor(draft: $draft, showsClear: false)
                .navigationTitle("Due")
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("No date") { clear(); dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }.fontWeight(.semibold)
                    }
                }
        }
        #if os(iOS)
        .presentationDetents([.large])
        #else
        .frame(minWidth: 380, minHeight: 560)
        #endif
    }
}

/// The round button in the corner.
///
/// Sized and placed against TickTick's: 56pt, 24pt in from the trailing edge,
/// sitting above the content rather than taking a strip of it. It is the only
/// control on the screen that is always in the same place, which is the point -
/// adding a task should never depend on which column is showing.
struct AddTaskButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(width: 56, height: 56)
                .background(Circle().fill(Color.accentColor))
                .shadow(color: .black.opacity(0.22), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add task")
        .padding(.trailing, 24)
        // Clears the search field, which floats at the very bottom of the list
        // on iOS and is inside the safe area, so the overlay lands on top of it
        // otherwise - caught by rendering the screen, not by reading the code.
        #if os(iOS)
        .padding(.bottom, 82)
        #else
        .padding(.bottom, 24)
        #endif
    }
}
