import SwiftUI
import SwiftData

struct SidebarView: View {
    @Binding var selection: Selection?
    @Environment(\.modelContext) private var context
    @Query(sort: \Board.sortIndex) private var boards: [Board]
    @Query(sort: \Tag.sortIndex) private var tags: [Tag]
    @Query private var allTasks: [TaskItem]

    @State private var editingBoard: Board?
    @State private var editingTag: Tag?
    @State private var addingBoard = false
    @State private var addingTag = false
    @State private var showingSettings = false
    @State private var assisting = false

    private var lists: [Board] { boards.filter { !$0.isInbox } }

    var body: some View {
        List(selection: $selection) {
            Section {
                row(.today, "Today", "sun.max")
                row(.next7, "Next 7 Days", "calendar")
                row(.all, "All", "list.bullet")
                ForEach(boards.filter(\.isInbox)) { b in
                    row(.board(b.name), b.name, b.symbol)
                }
            }

            Section {
                ForEach(lists) { board in
                    HStack {
                        Image(systemName: board.symbol).foregroundStyle(Color(hex: board.colorHex))
                        Text(board.name)
                        Spacer()
                        // Today, Next 7 Days and All were counted and the lists
                        // were not, because only those went through `row`. The
                        // list holding every task in the term showed nothing,
                        // which reads as empty.
                        badge(count(for: .board(board.name)))
                    }
                    .tag(Selection.board(board.name))
                    .contextMenu {
                        Button("Rename…") { editingBoard = board }
                        Button("Delete", role: .destructive) { deleteBoard(board) }
                    }
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) { deleteBoard(board) } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        Button { editingBoard = board } label: {
                            Label("Edit", systemImage: "pencil")
                        }.tint(.gray)
                    }
                }
                .onMove { from, to in reorder(lists, from: from, to: to) }
                .onDelete { idx in idx.map { lists[$0] }.forEach(deleteBoard) }

                Button { addingBoard = true } label: {
                    Label("Add list", systemImage: "plus").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            } header: { Text("Lists") }

            Section {
                ForEach(tags) { tag in
                    HStack {
                        Circle().fill(Color(hex: tag.colorHex)).frame(width: 9, height: 9)
                        Text(tag.name)
                        Spacer()
                        badge(count(for: .tag(tag.name)))
                    }
                    .tag(Selection.tag(tag.name))
                    .contextMenu {
                        Button("Edit…") { editingTag = tag }
                        Button("Delete", role: .destructive) { deleteTag(tag) }
                    }
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) { deleteTag(tag) } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        Button { editingTag = tag } label: {
                            Label("Edit", systemImage: "pencil")
                        }.tint(.gray)
                    }
                }
                .onMove { from, to in reorder(tags, from: from, to: to) }
                .onDelete { idx in idx.map { tags[$0] }.forEach(deleteTag) }

                Button { addingTag = true } label: {
                    Label("Add group", systemImage: "plus").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            } header: { Text("Groups") }

            Section {
                row(.completed, "Completed", "checkmark.circle")

                Button { assisting = true } label: {
                    Label {
                        Text("Assist")
                    } icon: {
                        Image(systemName: "sparkles").foregroundStyle(Color.accentColor)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .navigationTitle("Rung")
        .toolbar {
            #if os(iOS)
            ToolbarItem(placement: .topBarLeading) { EditButton() }
            #endif
            ToolbarItem {
                Button { showingSettings = true } label: { Image(systemName: "gearshape") }
            }
        }
        .sheet(isPresented: $addingBoard) { BoardEditor(board: nil) }
        .sheet(isPresented: $addingTag)   { TagEditor(tag: nil) }
        .sheet(item: $editingBoard) { BoardEditor(board: $0) }
        .sheet(item: $editingTag)   { TagEditor(tag: $0) }
        .sheet(isPresented: $showingSettings) { SettingsView() }
        #if DEBUG
        .task { if ProcessInfo.processInfo.arguments.contains("-openSettings") { showingSettings = true } }
        #endif
        .sheet(isPresented: $assisting) { AssistView() }
    }

    private func row(_ sel: Selection, _ title: String, _ symbol: String) -> some View {
        HStack {
            Label(title, systemImage: symbol)
            Spacer()
            // The number you glance at. Red when some of it is already late,
            // because a count that hides that is worse than no count.
            badge(count(for: sel), late: late(for: sel))
        }
        .tag(sel)
    }

    /// One shape for every count in the sidebar, so a list and a smart view
    /// never disagree about what a number looks like.
    @ViewBuilder
    private func badge(_ n: Int?, late: Bool = false) -> some View {
        if let n, n > 0 {
            Text("\(n)")
                .font(.caption)
                .foregroundStyle(late ? Color.red : Color.secondary)
        }
    }

    private func count(for sel: Selection) -> Int? {
        let cal = Calendar.current
        switch sel {
        case .today:
            let end = cal.date(bySettingHour: 23, minute: 59, second: 59, of: .now) ?? .now
            return allTasks.filter { !$0.isCompleted && ($0.dueDate.map { $0 <= end } ?? false) }.count
        case .next7:
            // To the end of the seventh day, not to this hour seven days out.
            // A deadline at 11:30 pm on day seven is still inside the week,
            // and a rolling 168 hours quietly drops it.
            let seventh = cal.date(byAdding: .day, value: 7, to: .now) ?? .now
            let end = cal.date(bySettingHour: 23, minute: 59, second: 59,
                               of: seventh) ?? seventh
            return allTasks.filter { !$0.isCompleted && ($0.dueDate.map { $0 <= end } ?? false) }.count
        case .all:
            return allTasks.filter { !$0.isCompleted }.count
        case .tag(let name):
            return allTasks.filter { !$0.isCompleted && ($0.tags ?? []).contains { $0.name == name } }.count
        case .board(let name):
            let inbox = boards.first { $0.name == name }?.isInbox ?? false
            return allTasks.filter {
                guard !$0.isCompleted else { return false }
                if $0.board == nil { return inbox }
                return $0.board?.name == name
            }.count
        default:
            return nil
        }
    }

    private func late(for sel: Selection) -> Bool {
        guard sel == .today || sel == .next7 || sel == .all else { return false }
        let start = Calendar.current.startOfDay(for: .now)
        return allTasks.contains { !$0.isCompleted && ($0.dueDate.map { $0 < start } ?? false) }
    }

    // MARK: Mutations

    private func deleteBoard(_ board: Board) {
        // Tasks in a deleted list fall back to the Inbox rather than vanishing.
        let inbox = boards.first(where: \.isInbox)
        for task in board.tasks ?? [] { task.board = inbox }
        if selection == .board(board.name) { selection = .today }
        context.delete(board)
        try? context.save()
    }

    private func deleteTag(_ tag: Tag) {
        if selection == .tag(tag.name) { selection = .today }
        context.delete(tag)
        try? context.save()
    }

    private func reorder<T: AnyObject>(_ items: [T], from: IndexSet, to: Int) {
        var working = items
        working.move(fromOffsets: from, toOffset: to)
        for (i, item) in working.enumerated() {
            if let b = item as? Board { b.sortIndex = i + 1 }
            if let t = item as? Tag   { t.sortIndex = i }
        }
        try? context.save()
    }
}

// MARK: - Editors

struct BoardEditor: View {
    let board: Board?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var boards: [Board]

    @State private var name = ""
    @State private var colorHex = Palette.colors[12]
    @State private var symbol = "list.bullet"

    private let symbols = ["list.bullet", "house", "book", "graduationcap", "briefcase",
                           "flask", "hammer", "heart", "cart", "airplane", "figure.run", "star"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") { TextField("", text: $name, prompt: Text("Capstone")) }
                Section("Icon") { SymbolGrid(symbols: symbols, selected: $symbol, tint: colorHex) }
                Section("Colour") { ColorGrid(selected: $colorHex) }
            }
            .navigationTitle(board == nil ? "New List" : "Edit List")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(board == nil ? "Add" : "Save") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let board {
                    name = board.name; colorHex = board.colorHex; symbol = board.symbol
                } else {
                    colorHex = Palette.next(after: boards.map(\.colorHex))
                }
            }
        }
        .popoverSized(width: 380, detents: [.medium, .large])
    }

    private func save() {
        let clean = name.trimmingCharacters(in: .whitespaces)
        if let board {
            board.name = clean; board.colorHex = colorHex; board.symbol = symbol
        } else {
            let next = (boards.map(\.sortIndex).max() ?? 0) + 1
            context.insert(Board(name: clean, symbol: symbol, colorHex: colorHex, sortIndex: next))
        }
        try? context.save()
        dismiss()
    }
}

struct TagEditor: View {
    let tag: Tag?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var tags: [Tag]

    @State private var name = ""
    @State private var colorHex = Palette.colors[0]

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") { TextField("", text: $name, prompt: Text("ORBIT 4Z07, Meal prep…")) }
                Section("Colour") { ColorGrid(selected: $colorHex) }
            }
            .navigationTitle(tag == nil ? "New Group" : "Edit Group")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(tag == nil ? "Add" : "Save") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let tag { name = tag.name; colorHex = tag.colorHex }
                else { colorHex = Palette.next(after: tags.map(\.colorHex)) }
            }
        }
        .popoverSized(width: 380, detents: [.medium, .large])
    }

    private func save() {
        let clean = name.trimmingCharacters(in: .whitespaces)
        if let tag { tag.name = clean; tag.colorHex = colorHex }
        else {
            let next = (tags.map(\.sortIndex).max() ?? -1) + 1
            context.insert(Tag(name: clean, colorHex: colorHex, sortIndex: next))
        }
        try? context.save()
        dismiss()
    }
}

struct ColorGrid: View {
    @Binding var selected: String

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 8),
                  spacing: 10) {
            ForEach(Palette.colors, id: \.self) { hex in
                Button { selected = hex } label: {
                    Circle()
                        .fill(Color(hex: hex))
                        .frame(height: 26)
                        .overlay(Circle().strokeBorder(Color.primary,
                                                       lineWidth: selected == hex ? 2.5 : 0))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 6)
    }
}

struct SymbolGrid: View {
    let symbols: [String]
    @Binding var selected: String
    let tint: String

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6),
                  spacing: 12) {
            ForEach(symbols, id: \.self) { s in
                Button { selected = s } label: {
                    Image(systemName: s)
                        .frame(height: 24)
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(selected == s ? Color(hex: tint) : Color.secondary)
                        .background(selected == s ? Color(hex: tint).opacity(0.15) : .clear,
                                    in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 6)
    }
}
