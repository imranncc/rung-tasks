import SwiftUI
import SwiftData
import PhotosUI
import UniformTypeIdentifiers

/// A chat. Say what changed, paste a screenshot of an announcement, or hand it
/// the whole course outline as a PDF. It reads your lists first, works out what
/// belongs where, and stages the changes as cards you tick through. Nothing
/// reaches your deadlines without a tap.
@MainActor
struct AssistView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @Query private var tasks: [TaskItem]
    @Query(sort: \Board.sortIndex) private var boards: [Board]
    @Query(sort: \Tag.sortIndex) private var courses: [Tag]
    @Query(sort: \LadderPreset.sortIndex) private var ladders: [LadderPreset]
    @Query(sort: \Conversation.updatedAt, order: .reverse) private var conversations: [Conversation]

    @AppStorage("ai.model") private var model = AssistModels.defaultModel

    @ObservedObject private var engine = AssistEngine.shared

    @State private var draft = ""
    @State private var photo: PhotosPickerItem?
    @State private var attachments: [AssistAttachment] = []
    @State private var showingFiles = false
    @State private var showingPhotos = false
    @State private var saveTask: Task<Void, Never>?
    @State private var previewing: AssistAttachment?

    @FocusState private var focused: Bool

    /// Files handed over by the share sheet. Empty when this is the app's own
    /// Assist page.
    private let seed: [AssistAttachment]
    /// Text that came with them, if any.
    private let seedText: String
    /// What Close does. The app dismisses a sheet; the share extension has no
    /// sheet to dismiss and must finish its request instead.
    private let onClose: (() -> Void)?

    init(seed: [AssistAttachment] = [],
         seedText: String = "",
         onClose: (() -> Void)? = nil) {
        self.seed = seed
        self.seedText = seedText
        self.onClose = onClose
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                thread
                Divider()
                composer
            }
            .navigationTitle("Assist")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { close() } }
                ToolbarItem(placement: .primaryAction) { historyMenu }
            }
            .fileImporter(isPresented: $showingFiles,
                          allowedContentTypes: [.pdf, .image],
                          allowsMultipleSelection: true) { result in
                attach(from: result)
            }
        }
        #if os(iOS)
        .presentationDetents([.large])
        #else
        // A macOS sheet sizes itself to its content, and nothing in here fixes a
        // width: the chip capsules ask for their ideal width, the text asks for
        // infinity, the scroll view asks the sheet, and past a certain thread
        // length the layout stops converging - one core pinned at 100% and the
        // window frozen mid-answer. A definite frame ends the argument.
        .frame(minWidth: 620, idealWidth: 720, maxWidth: 940,
               minHeight: 520, idealHeight: 720, maxHeight: .infinity)
        #endif
        .task { start() }
        .onChange(of: engine.revision) { _, _ in scheduleSave() }
        .onDisappear { saveTask?.cancel(); save() }
        .sheet(item: $previewing) { a in
            AttachmentPreview(attachment: a) { previewing = nil }
        }
    }

    // MARK: Thread

    private var thread: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    if engine.isEmpty { intro }
                    ForEach(engine.lines) { line in
                        row(line).id(line.id)
                    }
                    if engine.busy {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text(engine.status.isEmpty ? "Thinking" : engine.status)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 20)
                        .id("busy")
                    }
                }
                .padding(.vertical, 18)
            }
            .onChange(of: engine.lines.count) { _, _ in scroll(proxy) }
            .onChange(of: engine.busy) { _, _ in scroll(proxy) }
        }
    }

    private func scroll(_ proxy: ScrollViewProxy) {
        withAnimation(.easeOut(duration: 0.2)) {
            proxy.scrollTo(engine.busy ? AnyHashable("busy") : AnyHashable(engine.lines.last?.id ?? UUID()),
                           anchor: .bottom)
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 14) {
            Image(systemName: "sparkles")
                .font(.title)
                .foregroundStyle(Color.accentColor)
            Text("What's changed?")
                .font(.title3.weight(.semibold))
            VStack(alignment: .leading, spacing: 9) {
                example("text.bubble", "“4Z07 lab report moved to the 25th.”")
                example("photo", "A screenshot of the announcement.")
                example("doc.text", "The course outline PDF — I'll file the whole term.")
            }
            Text("I'll show you everything before it's saved.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 2)
        }
        .padding(.horizontal, 24)
        .padding(.top, 36)
    }

    private func example(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(width: 18)
            Text(text).font(.callout).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func row(_ line: AssistEngine.Line) -> some View {
        if line.role == .you {
            HStack {
                Spacer(minLength: 56)
                VStack(alignment: .trailing, spacing: 6) {
                    if !line.attachments.isEmpty {
                        // Sized down as they multiply, so a row of screenshots
                        // still fits the bubble instead of running off it.
                        let shown = Array(line.attachments.prefix(4))
                        let side: CGFloat = shown.count == 1 ? 132
                            : shown.count == 2 ? 96 : shown.count == 3 ? 72 : 56
                        HStack(spacing: 6) {
                            if line.attachments.count > shown.count {
                                Text("+\(line.attachments.count - shown.count)")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                            }
                            ForEach(shown) { a in
                                Button { previewing = a } label: {
                                    attachmentChip(a, thumbnail: side)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    if !line.text.isEmpty {
                        Text(line.text)
                            .font(.callout)
                            .padding(.horizontal, 13).padding(.vertical, 9)
                            .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 17))
                            .foregroundStyle(.white)
                    }
                }
            }
            .padding(.horizontal, 20)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                if !line.steps.isEmpty { steps(line.steps) }
                if !line.text.isEmpty {
                    Text(line.text)
                        .font(.callout)
                        .foregroundStyle(line.isError ? Color.red : Color.primary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if let ask = line.question { questionCard(ask) }
                if !line.changes.isEmpty { changeCard(line) }
            }
            .padding(.horizontal, 20)
        }
    }

    private func steps(_ steps: [AssistEngine.Step]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(steps) { step in
                HStack(spacing: 7) {
                    Image(systemName: step.symbol)
                        .font(.caption2)
                        .frame(width: 14)
                    Text(step.label).font(.caption)
                }
                .foregroundStyle(.secondary)
            }
        }
    }

    /// A question, answered by tapping. Cheaper than making him type, and it
    /// keeps the turn going rather than ending it.
    private func questionCard(_ ask: AssistEngine.Ask) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(ask.question)
                .font(.callout)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let chosen = ask.answered {
                Label(chosen, systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.green)
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { optionButtons(ask) }
                    VStack(alignment: .leading, spacing: 8) { optionButtons(ask) }
                }
            }
        }
        .padding(14)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.quaternary))
        .frame(maxWidth: 380, alignment: .leading)
    }

    @ViewBuilder
    private func optionButtons(_ ask: AssistEngine.Ask) -> some View {
        ForEach(Array(ask.options.enumerated()), id: \.offset) { i, option in
            Button(option) {
                Task { await engine.answer(option, snapshot: snapshot, model: model) }
            }
            .buttonStyle(.borderedProminent)
            .tint(i == 0 ? Color.accentColor : Color.secondary.opacity(0.5))
            .font(.callout)
            .disabled(engine.busy)
        }
    }

    // MARK: The card

    private func changeCard(_ line: AssistEngine.Line) -> some View {
        let sections = grouped(line.changes)
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(sections, id: \.name) { section in
                if sections.count > 1 || section.name != nil {
                    HStack {
                        Text(section.name ?? "Changes")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(section.changes.count)")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 6)
                }
                ForEach(section.changes) { change in
                    changeRow(change, line: line)
                    if change.id != section.changes.last?.id {
                        Divider().padding(.leading, 46)
                    }
                }
            }

            Divider()

            if let count = line.appliedCount {
                Label(count == 1 ? "1 change saved" : "\(count) changes saved",
                      systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.green)
                    .padding(.horizontal, 14).padding(.vertical, 11)
            } else {
                HStack(spacing: 10) {
                    Button("Discard") { engine.discard(line) }
                        .buttonStyle(.bordered)
                    Spacer()
                    Button(applyTitle(line)) { apply(line) }
                        .buttonStyle(.borderedProminent)
                        .disabled(line.selected.isEmpty)
                }
                .font(.callout)
                .padding(.horizontal, 14).padding(.vertical, 11)
            }
        }
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.quaternary))
        .frame(maxWidth: 380, alignment: .leading)
    }

    private func applyTitle(_ line: AssistEngine.Line) -> String {
        let n = line.selected.count
        return n == line.changes.count ? "Save all \(n)" : "Save \(n)"
    }

    private func changeRow(_ change: AssistChange, line: AssistEngine.Line) -> some View {
        let on = line.selected.contains(change.id)
        return Button {
            engine.toggle(change, in: line)
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .font(.body)
                    .foregroundStyle(on ? Color.accentColor : Color.secondary.opacity(0.55))
                    .padding(.top, 1)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: change.symbol)
                            .font(.caption)
                            .foregroundStyle(tint(change))
                        Text(change.subject)
                            .font(.callout.weight(.medium))
                            .strikethrough(change.kind == .deleteTask)
                            .multilineTextAlignment(.leading)
                    }

                    if let due = change.dueDate() {
                        Text(due, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    chips(change)

                    if let why = change.why, !why.isEmpty {
                        Text(why)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .padding(.horizontal, 14).padding(.vertical, 10)
            .opacity(on ? 1 : 0.5)
        }
        .buttonStyle(.plain)
        .disabled(line.appliedCount != nil)
    }

    @ViewBuilder
    private func chips(_ change: AssistChange) -> some View {
        let mins = ReminderResolver.minutes(for: change, ladders: ladderMap)
        let repeats = change.repeatValue
        if !mins.isEmpty || repeats.isRepeating || change.course != nil {
            HStack(spacing: 6) {
                if !mins.isEmpty {
                    // A long ladder would wrap the capsule onto a second line and break
                    // its background, so it summarises past four.
                    let shown = mins.prefix(4).map(AssistEngine.offset).joined(separator: " · ")
                    let extra = mins.count - 4
                    chip("bell.fill", extra > 0 ? "\(shown) +\(extra)" : shown)
                }
                if repeats.isRepeating {
                    chip("arrow.triangle.2.circlepath", repeats.label)
                }
                if let course = change.course {
                    chip("tag.fill", course)
                }
            }
        }
    }

    private func chip(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).font(.system(size: 8))
            Text(text).font(.caption2).lineLimit(1).truncationMode(.tail)
        }
        .fixedSize(horizontal: true, vertical: false)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 6).padding(.vertical, 3)
        .background(.quaternary.opacity(0.6), in: Capsule())
    }

    private func tint(_ change: AssistChange) -> Color {
        switch change.kind {
        case .createTask, .createList, .createCourse, .createLadder: .green
        case .updateTask: .orange
        case .deleteTask: .red
        }
    }

    private struct ChangeGroup { var name: String?; var changes: [AssistChange] }

    /// Keeps the model's own ordering, but pulls same-group rows together so a
    /// course's twelve items read as one block.
    private func grouped(_ changes: [AssistChange]) -> [ChangeGroup] {
        var order: [String?] = []
        var buckets: [String?: [AssistChange]] = [:]
        for change in changes {
            let key = change.group?.isEmpty == false ? change.group : nil
            if buckets[key] == nil { order.append(key); buckets[key] = [] }
            buckets[key]?.append(change)
        }
        return order.map { ChangeGroup(name: $0, changes: buckets[$0] ?? []) }
    }

    // MARK: Composer

    private var composer: some View {
        VStack(spacing: 8) {
            if !attachments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(attachments) { a in
                            Button { previewing = a } label: {
                                attachmentChip(a, onRemove: {
                                    attachments.removeAll { $0.id == a.id }
                                })
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }

            HStack(spacing: 10) {
                Menu {
                    Button { showingFiles = true } label: {
                        Label("Files…", systemImage: "doc")
                    }
                    #if os(iOS)
                    Button { showingPhotos = true } label: {
                        Label("Photos…", systemImage: "photo")
                    }
                    #endif
                } label: {
                    Image(systemName: "plus.circle")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .menuStyle(.button)
                .buttonStyle(.plain)

                TextField("", text: $draft, prompt: Text("Message"), axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...6)
                    .focused($focused)
                    .padding(.horizontal, 13).padding(.vertical, 8)
                    .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 19))
                    .onSubmit(send)

                #if os(iOS)
                // Assist is where the long, awkward sentences go - "move
                // everything for 4Z09 back a week" - which is exactly the kind
                // of thing nobody types on a phone.
                MicButton(text: $draft, size: .title3)
                #endif

                Button(action: send) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                        .foregroundStyle(canSend ? Color.accentColor : Color.secondary.opacity(0.5))
                }
                .buttonStyle(.plain)
                .disabled(!canSend)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 10)
        }
        .padding(.top, 10)
        #if os(iOS)
        .photosPicker(isPresented: $showingPhotos, selection: $photo, matching: .images)
        #endif
        .onChange(of: photo) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let a = AssistAttachment.make(data: data, name: "Screenshot") {
                    attachments.append(a)
                }
                photo = nil
            }
        }
    }

    /// What he handed over. Pass `thumbnail` for the version that sits in the
    /// thread; leave it off for the composer's labelled row.
    ///
    /// A reopened chat has no bytes left - only the name and kind survive - so
    /// anything without a picture falls back to the label rather than becoming
    /// an anonymous grey square.
    private func attachmentChip(_ a: AssistAttachment,
                                thumbnail side: CGFloat? = nil,
                                onRemove: (() -> Void)? = nil) -> some View {
        let picture: Image? = {
            guard case .image = a.kind else { return nil }
            // Falls back to the file on disk, so a reopened chat still draws its
            // thumbnail instead of an anonymous placeholder.
            return AttachmentStore.bytes(for: a).flatMap(image)
        }()
        return Group {
            if let side, let picture {
                picture.resizable().scaledToFill()
                    .frame(width: side, height: side)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(.quaternary, lineWidth: 1))
            } else {
                HStack(spacing: 7) {
                    if let picture {
                        picture.resizable().scaledToFill()
                            .frame(width: 30, height: 30)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    } else {
                        Image(systemName: a.isPDF ? "doc.text.fill" : "photo.fill")
                            .font(.callout)
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 30, height: 30)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(a.name).font(.caption.weight(.medium)).lineLimit(1)
                        Text(a.summary).font(.caption2).foregroundStyle(.secondary)
                    }
                    if let onRemove {
                        Button(action: onRemove) {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(6)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }

    private var canSend: Bool {
        !engine.busy && (!draft.trimmingCharacters(in: .whitespaces).isEmpty || !attachments.isEmpty)
    }

    // MARK: Behaviour

    /// Everything the assistant is allowed to read before it decides anything.
    private var snapshot: AssistSnapshot {
        AssistSnapshot(
            tasks: tasks.map {
                .init(title: $0.title, due: $0.dueDate, ladder: $0.ladderID,
                      course: ($0.tags ?? []).first?.name, list: $0.board?.name,
                      repeatLabel: $0.repeatRule.label, completed: $0.isCompleted)
            },
            lists: boards.map(\.name),
            courses: courses.map(\.name),
            ladders: ladders.map { .init(name: $0.name, minutes: $0.minutes) })
    }

    private var ladderMap: [String: [Int]] {
        Dictionary(uniqueKeysWithValues: ladders.map { ($0.name, $0.minutes) })
    }

    // MARK: History

    /// The toolbar button doubles as the way back into anything you said
    /// before, so leaving the page stops being a way to lose work.
    private var historyMenu: some View {
        Menu {
            Button { startNewChat() } label: { Label("New chat", systemImage: "square.and.pencil") }
            if !recentChats.isEmpty {
                Section("Recent") {
                    ForEach(recentChats) { chat in
                        Button { open(chat) } label: {
                            if chat.id == current?.id {
                                Label(chat.displayTitle, systemImage: "checkmark")
                            } else {
                                Text(chat.displayTitle)
                            }
                        }
                    }
                }
            }
        } label: {
            Image(systemName: "clock.arrow.circlepath")
        }
        .help("Chats")
    }

    private var recentChats: [Conversation] { Array(conversations.prefix(15)) }

    private func close() {
        saveTask?.cancel()
        save()
        if let onClose { onClose() } else { dismiss() }
    }

    /// Opening the page resumes where he left off. Arriving from the share
    /// sheet does not: he is filing a particular thing, and dropping it into
    /// the middle of an old thread would be the wrong conversation.
    private func start() {
        guard !seed.isEmpty || !seedText.isEmpty else {
            openMostRecent()
            return
        }
        startNewChat()
        attachments = seed
        draft = seedText
    }

    /// Derived from the engine rather than held here, because this view comes
    /// and goes with the sheet and the conversation it is writing to must not.
    private var current: Conversation? {
        guard let id = engine.conversationID else { return nil }
        return conversations.first { $0.id == id }
    }

    /// Reopening should feel like you never left, so the newest chat comes back
    /// on its own rather than greeting you with an empty box.
    private func openMostRecent() {
        guard engine.conversationID == nil, engine.isEmpty,
              let newest = conversations.first else { return }
        engine.conversationID = newest.id
        engine.restore(thread: newest.threadData,
                       wire: newest.wireData,
                       refCounter: newest.refCounter)
    }

    private func open(_ chat: Conversation) {
        guard chat.id != engine.conversationID else { return }
        save()
        engine.conversationID = chat.id
        draft = ""
        attachments = []
        engine.restore(thread: chat.threadData, wire: chat.wireData, refCounter: chat.refCounter)
    }

    private func startNewChat() {
        save()
        engine.reset()
        draft = ""
        attachments = []
    }

    /// The engine ticks `revision` for every line it touches, so one turn moves
    /// it dozens of times. Writing the thread out on each tick forces a second
    /// view update on top of the one the change already caused, and on a long
    /// thread that is enough to tip the layout into thrashing. Coalesce, and
    /// hop off the update pass while we are at it - writing to the store from
    /// inside it makes the @Query above invalidate this same view mid-pass.
    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            save()
        }
    }

    /// Writes the thread back to its row. Called every time the engine goes
    /// quiet and again on the way out, because a sheet can be dismissed
    /// mid-thought and an unsaved batch is the expensive thing to lose.
    private func save() {
        guard !engine.isEmpty else { return }
        let chat: Conversation
        if let existing = current {
            chat = existing
        } else {
            chat = Conversation(title: ThreadStore.title(from: firstThing))
            context.insert(chat)
            engine.conversationID = chat.id
        }
        if chat.title.isEmpty || chat.title == "New chat" {
            chat.title = ThreadStore.title(from: firstThing)
        }
        chat.threadData = engine.exportThread()
        chat.wireData = engine.exportWire()
        chat.refCounter = engine.currentRefCounter
        chat.updatedAt = .now
        do {
            try context.save()
        } catch {
            // A conversation that silently fails to save is the whole bug this
            // work exists to fix, so it does not get to fail quietly.
            NSLog("[Rung] conversation save failed: %@", String(describing: error))
        }
    }

    /// What you opened with, which is nearly always the best name for a chat.
    private var firstThing: String {
        guard let line = engine.lines.first(where: { $0.role == .you }) else { return "" }
        if !line.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return line.text }
        return line.attachments.first?.name ?? ""
    }

    private func send() {
        guard canSend else { return }
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let files = attachments
        // Clearing a focused vertical TextField can be undone by the edit UIKit
        // is still holding, so clear now and assert it again on the next tick.
        // Without both, the message goes out and the text sits there afterwards.
        draft = ""
        attachments = []
        DispatchQueue.main.async { if !draft.isEmpty { draft = "" } }
        Task { await engine.send(text: text, attachments: files, snapshot: snapshot, model: model) }
    }

    private func apply(_ line: AssistEngine.Line) {
        let chosen = line.changes.filter { line.selected.contains($0.id) }
        let count = ChangeApplier.apply(chosen, in: context)
        engine.markApplied(count, in: line)
        save()
        Task { await NotificationScheduler.shared.refresh(context: context) }
    }

    private func attach(from result: Result<[URL], Error>) {
        guard case .success(let urls) = result else { return }
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url),
                  let a = AssistAttachment.make(data: data,
                                                name: url.deletingPathExtension().lastPathComponent)
            else { continue }
            attachments.append(a)
        }
    }

    private func image(_ data: Data) -> Image? {
        #if os(iOS)
        UIImage(data: data).map(Image.init(uiImage:))
        #else
        NSImage(data: data).map(Image.init(nsImage:))
        #endif
    }
}
