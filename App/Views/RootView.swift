import SwiftUI
import SwiftData

enum Selection: Hashable {
    case today, next7, all, board(String), tag(String), completed

    /// The list the app opens on, and the one a task falls into when it is
    /// filed nowhere else. Named rather than found by `isInbox` because the
    /// opening selection is resolved before the store is readable.
    static let inboxName = "Inbox"
    static var inbox: Selection { .board(inboxName) }
}

struct RootView: View {
    #if DEBUG
    @State private var selection: Selection? = RootView.initialSelection
    #else
    @State private var selection: Selection? = .inbox
    #endif
    @State private var selectedTask: TaskItem?
    @State private var assisting = false
    @State private var adding = false
    @State private var askedAbout: String?
    #if DEBUG
    /// `simctl launch … -openAssist` drops straight into the chat, so the screen
    /// can be reviewed without driving taps into the simulator.
    private let openAssistOnLaunch = ProcessInfo.processInfo.arguments.contains("-openAssist")

    /// `simctl launch … -select next7` / `-openTask "Design review"`. Screenshots
    /// of the week view and of a task's ladder need two taps each, and typing into
    /// the simulator drops characters, so the two screens are addressable directly.
    private static func arg(_ name: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    /// Resolved before the first render rather than in `.task`, so the list is
    /// never built once for Today and again for the list actually asked for -
    /// the second build raced anything keyed off the first one's contents.
    static var initialSelection: Selection? {
        switch arg("-select") {
        case "next7":       return .next7
        case "all":         return .all
        case "none":        return nil
        case "completed":   return .completed
        case "today":       return .today
        case "inbox":       return .inbox
        case .some(let n) where !n.isEmpty: return .board(n)
        default:            return .inbox
        }
    }
    #endif
    @AppStorage("appearance") private var appearance = Appearance.light
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query private var boards: [Board]
    @Query private var tags: [Tag]
    @StateObject private var router = NotificationRouter.shared

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $selection)
                .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 280)
        } content: {
            TaskListView(selection: selection, selectedTask: $selectedTask)
                .navigationSplitViewColumnWidth(min: 280, ideal: 330, max: 460)
                .toolbar {
                    ToolbarItem {
                        Button { assisting = true } label: {
                            Image(systemName: "sparkles")
                        }
                    }
                }
        } detail: {
            if let task = selectedTask {
                TaskDetailView(task: task, openDateOnAppear: askedAbout == task.uid)
            } else {
                ContentUnavailableView("No task selected",
                                       systemImage: "checkmark.circle",
                                       description: Text("Pick a task to see its reminders."))
            }
        }
        // The add button lives HERE, not in the list column.
        //
        // It used to be a field inside TaskListView, which meant it existed
        // only when that column was on screen - so on a phone the widget's plus
        // opened the app onto a sidebar with nothing to focus, and nothing
        // happened. Owned by the root, one button is always in the same corner
        // whichever column is showing, and the widget has something to open.
        .overlay(alignment: .bottomTrailing) {
            if canAdd { AddTaskButton { adding = true } }
        }
        .sheet(isPresented: $adding) {
            AddTaskSheet(board: targetBoard, tag: impliedTag, impliedDue: impliedDue)
        }
        // The widget's plus cannot hand the app a payload, only launch it, so
        // the intent leaves a flag in the shared defaults. Spend it once - read
        // twice and the sheet would reopen every time the app came forward.
        .onAppear(perform: consumeWidgetAdd)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { consumeWidgetAdd() }
        }
        .preferredColorScheme(appearance.colorScheme)
        // Answering "Set time" on a notification has to land on the task it
        // asked about, with the date sheet already open - anything less and the
        // person is hunting through a list for the row they were just asked
        // about.
        .onChange(of: router.openTaskUID) { _, uid in
            guard let uid,
                  let match = ((try? context.fetch(FetchDescriptor<TaskItem>())) ?? [])
                    .first(where: { $0.uid == uid }) else { return }
            askedAbout = uid
            selection = selection ?? .inbox
            selectedTask = match
            router.openTaskUID = nil
        }
        .sheet(isPresented: $assisting) { AssistView() }
        #if DEBUG
        .task {
            if let needle = Self.arg("-openTask") {
                let all = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
                selectedTask = all.first { $0.title.localizedCaseInsensitiveContains(needle) }
            }
            if openAssistOnLaunch { assisting = true }
            // The add sheet is a screen like any other and has to be looked at
            // before it ships; driving a tap into the simulator is unreliable.
            if ProcessInfo.processInfo.arguments.contains("-openAdd") { adding = true }
        }
        #endif
    }

    // MARK: Adding

    /// Completed is a record, not a place you file new work, so the button is
    /// not offered there.
    private var canAdd: Bool { selection != .completed }

    private func consumeWidgetAdd() {
        guard RungStore.defaults.bool(forKey: RungStore.widgetWantsAddKey) else { return }
        RungStore.defaults.set(false, forKey: RungStore.widgetWantsAddKey)
        if selection == .completed { selection = .inbox }
        adding = true
    }

    /// Adding from Today means due today. Adding from a list with no date in
    /// its name means no date, because inventing one is how a task acquires a
    /// deadline nobody set.
    private var impliedDue: Date? {
        let cal = Calendar.current
        switch selection {
        case .today, .next7: return cal.date(bySettingHour: 23, minute: 59, second: 0, of: .now)
        default: return nil
        }
    }

    private var targetBoard: Board? {
        if case .board(let name) = selection { return boards.first { $0.name == name } }
        return boards.first(where: \.isInbox) ?? boards.first
    }

    private var impliedTag: Tag? {
        if case .tag(let name) = selection { return tags.first { $0.name == name } }
        return nil
    }
}
