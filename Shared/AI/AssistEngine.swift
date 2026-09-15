import Foundation
#if canImport(PDFKit)
import PDFKit
#endif

// MARK: - Attachments

/// Something handed to the assistant alongside a message: a screenshot of an
/// announcement, or a PDF of a course outline.
public struct AssistAttachment: Identifiable, Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        case image(mediaType: String)
        case pdf(pages: Int)
    }

    public let id: UUID
    public var kind: Kind
    public var name: String
    public var data: Data
    /// Set once the chat has been saved and the bytes moved to disk. See
    /// AttachmentStore for why they do not live in the thread.
    public var fileName: String?

    public init(id: UUID = UUID(), kind: Kind, name: String,
                data: Data, fileName: String? = nil) {
        self.id = id; self.kind = kind; self.name = name
        self.data = data; self.fileName = fileName
    }

    /// Typed from the bytes rather than the filename, because a screenshot
    /// shared in from Photos usually arrives without one.
    public static func make(data: Data, name: String) -> AssistAttachment? {
        guard data.count > 4 else { return nil }
        let head = [UInt8](data.prefix(5))
        if head.starts(with: [0x25, 0x50, 0x44, 0x46]) {
            return AssistAttachment(kind: .pdf(pages: pageCount(data)), name: name, data: data)
        }
        if head.starts(with: [0x89, 0x50, 0x4E, 0x47]) {
            return AssistAttachment(kind: .image(mediaType: "image/png"), name: name, data: data)
        }
        if head.starts(with: [0xFF, 0xD8, 0xFF]) {
            return AssistAttachment(kind: .image(mediaType: "image/jpeg"), name: name, data: data)
        }
        if head.starts(with: [0x47, 0x49, 0x46]) {
            return AssistAttachment(kind: .image(mediaType: "image/gif"), name: name, data: data)
        }
        if data.count > 12, [UInt8](data[8..<12]) == [0x57, 0x45, 0x42, 0x50] {
            return AssistAttachment(kind: .image(mediaType: "image/webp"), name: name, data: data)
        }
        return nil
    }

    private static func pageCount(_ data: Data) -> Int {
        #if canImport(PDFKit)
        return PDFDocument(data: data)?.pageCount ?? 0
        #else
        return 0
        #endif
    }

    public var isPDF: Bool { if case .pdf = kind { return true }; return false }

    public var summary: String {
        switch kind {
        case .image: "Image"
        case .pdf(let pages): pages > 0 ? "PDF \u{00B7} \(pages) page\(pages == 1 ? "" : "s")" : "PDF"
        }
    }

    /// PDFs go as `document`, which is what lets the model see a schedule's
    /// table layout rather than a soup of extracted words.
    var contentBlock: [String: Any] {
        switch kind {
        case .image(let mediaType):
            ["type": "image",
             "source": ["type": "base64", "media_type": mediaType,
                        "data": data.base64EncodedString()]]
        case .pdf:
            ["type": "document",
             "source": ["type": "base64", "media_type": "application/pdf",
                        "data": data.base64EncodedString()]]
        }
    }
}

// MARK: - What the assistant can see

public struct AssistSnapshot: Sendable {
    public struct Item: Sendable {
        public var title: String
        public var due: Date?
        public var ladder: String?
        public var course: String?
        public var list: String?
        public var repeatLabel: String
        public var completed: Bool
        public init(title: String, due: Date?, ladder: String?, course: String?,
                    list: String?, repeatLabel: String, completed: Bool) {
            self.title = title; self.due = due; self.ladder = ladder; self.course = course
            self.list = list; self.repeatLabel = repeatLabel; self.completed = completed
        }
    }
    public struct LadderInfo: Sendable {
        public var name: String
        public var minutes: [Int]
        public init(name: String, minutes: [Int]) { self.name = name; self.minutes = minutes }
    }

    public var tasks: [Item]
    public var lists: [String]
    public var courses: [String]
    public var ladders: [LadderInfo]
    public var zone: TimeZone

    public init(tasks: [Item], lists: [String], courses: [String],
                ladders: [LadderInfo], zone: TimeZone = .current) {
        self.tasks = tasks; self.lists = lists; self.courses = courses
        self.ladders = ladders; self.zone = zone
    }

    public var ladderMinutes: [String: [Int]] {
        Dictionary(uniqueKeysWithValues: ladders.map { ($0.name, $0.minutes) })
    }
}

// MARK: - Engine

/// The conversation. Multi-turn, with tools: it reads your lists, reads how you
/// already work, asks when something is genuinely ambiguous, then stages changes.
@MainActor
public final class AssistEngine: ObservableObject {

    public struct Ask: Identifiable, Sendable, Equatable {
        public let id = UUID()
        public var question: String
        public var options: [String]
        public var answered: String?
        var toolUseID: String = ""
    }

    public struct Line: Identifiable, Sendable {
        public let id = UUID()
        public var role: Role
        public var text: String = ""
        public var attachments: [AssistAttachment] = []
        public var steps: [Step] = []
        public var changes: [AssistChange] = []
        public var selected: Set<UUID> = []
        public var question: Ask?
        public var appliedCount: Int?
        public var isError = false
        public enum Role: Sendable { case you, assistant }
    }

    public struct Step: Identifiable, Sendable {
        public let id = UUID()
        public var symbol: String
        public var label: String
    }

    @Published public private(set) var lines: [Line] = [] { didSet { revision &+= 1 } }

    /// Ticks on every change to the thread. `busy` is no use as a save signal:
    /// a turn that fails before its first suspension goes true and back to
    /// false inside one runloop pass, so nothing downstream ever sees the edge
    /// and the conversation is quietly lost.
    @Published public private(set) var revision = 0
    @Published public private(set) var busy = false
    @Published public private(set) var status: String = ""

    /// Raw API messages. Assistant turns are echoed back byte-for-byte so
    /// tool_use and thinking blocks keep their signatures.
    private var wire: [[String: Any]] = []
    private var snapshot = AssistSnapshot(tasks: [], lists: [], courses: [], ladders: [])
    /// Extended thinking, dropped automatically if a model refuses it.
    private var thinking = true
    /// Set while a question is on screen, so the loop can pick up where it left off.
    private var pendingAsk: Ask?
    /// Which line holds the batch still awaiting approval. A reply from him while
    /// this is set is a correction to that card, not a fresh request.
    private var stagedSlot: Int?
    private var refCounter = 0

    /// One engine for the whole app. The chat used to be born and killed with
    /// the sheet, so closing it mid-answer threw the reply away. Now the sheet
    /// is only a window onto something that keeps running.
    public static let shared = AssistEngine()

    /// Which saved conversation this thread belongs to, so reopening the sheet
    /// writes back to the same row instead of spawning a new one each time.
    public var conversationID: String?

    public init() {}

    public func reset() {
        lines.removeAll(); wire.removeAll(); status = ""
        pendingAsk = nil; stagedSlot = nil; refCounter = 0
        conversationID = nil
    }

    public var isEmpty: Bool { lines.isEmpty }

    // MARK: Sending

    public func send(text: String,
                     attachments: [AssistAttachment],
                     snapshot: AssistSnapshot,
                     model: String) async {
        self.snapshot = snapshot
        lines.append(Line(role: .you, text: text, attachments: attachments))

        if let complaint = validate(attachments) {
            lines.append(Line(role: .assistant, text: complaint, isError: true))
            return
        }
        // Screened before anything expensive runs, and before the message
        // reaches the wire - a refusal must not leave half a turn behind for
        // the next request to trip over.
        busy = true
        status = "Checking"
        let verdict = await Gatekeeper.check(text: text,
                                             attachments: attachments,
                                             correcting: stagedSlot != nil)
        busy = false
        status = ""
        if case .refused(let line) = verdict {
            lines.append(Line(role: .assistant, text: line, isError: true))
            return
        }

        var blocks: [[String: Any]] = attachments.map(\.contentBlock)
        blocks.append(["type": "text", "text": text.isEmpty
                       ? "(no message - work from the attachment)" : text])
        wire.append(["role": "user", "content": blocks])

        lines.append(Line(role: .assistant))
        await runLoop(model: model, slot: lines.count - 1)
    }

    /// His tap on one of the assistant's options. Feeds back as the tool result
    /// and the same turn carries on, so it reads as one exchange rather than two.
    public func answer(_ option: String, snapshot: AssistSnapshot, model: String) async {
        guard let ask = pendingAsk else {
            // The card outlived the turn that raised it. Say it the way he
            // would have typed it rather than swallowing the tap.
            if let i = lines.lastIndex(where: { $0.question?.answered == nil && $0.question != nil }) {
                lines[i].question?.answered = option
            }
            await send(text: option, attachments: [], snapshot: snapshot, model: model)
            return
        }
        pendingAsk = nil
        if let i = lines.lastIndex(where: { $0.question?.id == ask.id }) {
            lines[i].question?.answered = option
        }
        wire.append(["role": "user",
                     "content": [["type": "tool_result",
                                  "tool_use_id": ask.toolUseID,
                                  "content": option]]])
        lines.append(Line(role: .assistant))
        await runLoop(model: model, slot: lines.count - 1)
    }

    private func runLoop(model: String, slot: Int) async {
        busy = true
        defer { busy = false; status = "" }
        do {
            for round in 0..<10 {
                status = round == 0 ? "Thinking" : "Working"
                let turn = try await callAPI(model: model)

                if !turn.text.isEmpty {
                    lines[slot].text = lines[slot].text.isEmpty
                        ? turn.text : lines[slot].text + "\n\n" + turn.text
                }
                wire.append(["role": "assistant", "content": turn.rawContent])
                guard !turn.toolUses.isEmpty else { break }

                var results: [[String: Any]] = []
                var paused = false
                for use in turn.toolUses {
                    if use.name == "ask" {
                        var ask = Ask(question: use.input["question"] as? String ?? "Which one?",
                                      options: (use.input["options"] as? [String]) ?? [])
                        ask.toolUseID = use.id
                        guard !ask.options.isEmpty else {
                            results.append(["type": "tool_result", "tool_use_id": use.id,
                                            "content": "No options given. Decide it yourself."])
                            continue
                        }
                        pendingAsk = ask
                        lines[slot].question = ask
                        paused = true
                        break
                    }
                    let (label, symbol, output) = run(use, slot: slot)
                    lines[slot].steps.append(Step(symbol: symbol, label: label))
                    status = label
                    results.append(["type": "tool_result", "tool_use_id": use.id,
                                    "content": output])
                }
                // A question stops the turn here; `answer` resumes it.
                if paused { break }
                wire.append(["role": "user", "content": results])
            }
        } catch {
            lines[slot].text = (error as? LocalizedError)?.errorDescription
                ?? error.localizedDescription
            lines[slot].isError = true
        }

        lines[slot].selected = Set(lines[slot].changes.map(\.id))
        if lines[slot].text.isEmpty && lines[slot].changes.isEmpty
            && lines[slot].question == nil && !lines[slot].isError {
            lines[slot].text = "I didn't find anything to change."
        }
    }

    private func validate(_ attachments: [AssistAttachment]) -> String? {
        let bytes = attachments.reduce(0) { $0 + $1.data.count }
        if bytes > 20_000_000 {
            return "That's \(bytes / 1_000_000) MB of attachments - too big for one message. Split the PDF and send it in halves."
        }
        for a in attachments {
            if case .pdf(let pages) = a.kind {
                if pages == 0 { return "I couldn't open \(a.name). If it's password-protected, export an unlocked copy." }
                if pages > 100 { return "\(a.name) is \(pages) pages; the limit for one message is 100. Send the schedule section on its own." }
            }
        }
        return nil
    }

    // MARK: Tools

    private struct ToolUse { var id: String; var name: String; var input: [String: Any] }

    private func run(_ use: ToolUse, slot: Int) -> (String, String, String) {
        switch use.name {
        case "list_structure":
            return ("Read how you already work", "person.text.rectangle", structureText())

        case "list_tasks":
            let query = (use.input["query"] as? String)?.lowercased()
            let includeDone = use.input["include_completed"] as? Bool ?? false
            let matches = snapshot.tasks.filter { t in
                (includeDone || !t.completed) &&
                (query.map { t.title.lowercased().contains($0) } ?? true)
            }
            let label = query.map { "Searched your tasks for \u{201C}\($0)\u{201D}" }
                ?? "Read your task list"
            return (label, "list.bullet", tasksText(matches))

        case "stage_changes":
            var changes = decode(use.input["changes"] as? [[String: Any]] ?? [])
            for i in changes.indices {
                refCounter += 1
                changes[i].ref = "c\(refCounter)"
            }
            lines[slot].changes.append(contentsOf: changes)
            if !changes.isEmpty { stagedSlot = slot }
            let label = changes.count == 1 ? "Drafted 1 change" : "Drafted \(changes.count) changes"
            let note = changes.isEmpty
                ? "No changes staged."
                : "Staged \(changes.count): \(changes.map(\.ref).joined(separator: ", ")). "
                    + "On screen awaiting approval - amend these rather than staging them again."
            return (label, "square.and.pencil", note)

        case "list_staged":
            return ("Re-read what's on screen", "rectangle.and.pencil.and.ellipsis", stagedText())

        case "amend_staged":
            guard let ref = use.input["ref"] as? String,
                  let at = stagedSlot, lines.indices.contains(at),
                  let i = lines[at].changes.firstIndex(where: { $0.ref == ref })
            else {
                return ("Couldn't find that row", "exclamationmark.triangle",
                        "No staged change with that ref. Call list_staged first.")
            }
            let touched = lines[at].changes[i].amend(with: use.input)
            let subject = lines[at].changes[i].subject
            guard !touched.isEmpty else {
                return ("Nothing to change on \(subject)", "exclamationmark.triangle",
                        "No fields given, so \(ref) is unchanged.")
            }
            return ("Updated \(subject) - \(touched.joined(separator: ", "))", "pencil",
                    "Amended \(ref): \(touched.joined(separator: ", ")).")

        case "drop_staged":
            guard let ref = use.input["ref"] as? String,
                  let at = stagedSlot, lines.indices.contains(at),
                  let i = lines[at].changes.firstIndex(where: { $0.ref == ref })
            else {
                return ("Couldn't find that row", "exclamationmark.triangle",
                        "No staged change with that ref. Call list_staged first.")
            }
            let removed = lines[at].changes.remove(at: i)
            lines[at].selected.remove(removed.id)
            return ("Dropped \(removed.subject)", "minus.circle", "Removed \(ref).")

        default:
            return ("Unknown tool \(use.name)", "questionmark.circle", "No such tool.")
        }
    }

    /// The card as the model needs to see it in order to correct it.
    func stagedText() -> String {
        guard let at = stagedSlot, lines.indices.contains(at),
              !lines[at].changes.isEmpty else { return "(nothing staged)" }
        let ladders = snapshot.ladderMinutes
        return lines[at].changes.map { c in
            var row = "\(c.ref): \(c.kind.rawValue) \(c.subject)"
            if let d = c.due { row += " | due \(d)" }
            if let l = c.ladder { row += " | ladder \(l)" }
            let mins = ReminderResolver.minutes(for: c, ladders: ladders)
            if !mins.isEmpty {
                row += " | reminders \(mins.map(Self.offset).joined(separator: ", "))"
            }
            if c.repeatValue.isRepeating { row += " | repeats \(c.repeatValue.label)" }
            if let g = c.course { row += " | course \(g)" }
            if let m = c.minutes {
                row += " | ladder offsets \(m.map(String.init).joined(separator: ", "))"
            }
            return row
        }.joined(separator: "\n")
    }

    private func decode(_ raw: [[String: Any]]) -> [AssistChange] {
        raw.compactMap { dict in
            guard let data = try? JSONSerialization.data(withJSONObject: dict) else { return nil }
            return try? JSONDecoder().decode(AssistChange.self, from: data)
        }
    }

    /// Structure plus the derived read of his habits. This is the whole reason
    /// he doesn't have to explain himself.
    private func structureText() -> String {
        let ladders = snapshot.ladders.map { l in
            "- \(l.name): \(l.minutes.sorted(by: >).map(Self.offset).joined(separator: ", "))"
        }.joined(separator: "\n")

        let profiles = ContextProfile.profiles(from: snapshot.tasks, zone: snapshot.zone)
        let perCourse = profiles.isEmpty
            ? "(no course has tasks yet)"
            : profiles.map { "  " + ContextProfile.describe($0) }.joined(separator: "\n")
        let overall = ContextProfile.describe(
            ContextProfile.overall(from: snapshot.tasks, zone: snapshot.zone))

        return """
        Lists: \(snapshot.lists.isEmpty ? "(none)" : snapshot.lists.joined(separator: ", "))
        Courses: \(snapshot.courses.isEmpty ? "(none)" : snapshot.courses.joined(separator: ", "))
        Ladders:
        \(ladders.isEmpty ? "(none)" : ladders)

        How each course is actually run (counts are from his own tasks):
        \(perCourse)

        Across everything:
          \(overall)
        """
    }

    private func tasksText(_ items: [AssistSnapshot.Item]) -> String {
        guard !items.isEmpty else { return "(no matching tasks)" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = snapshot.zone
        f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return items.prefix(250).map { t in
            var row = "- \(t.title) | due \(t.due.map(f.string(from:)) ?? "none")"
            if let c = t.course { row += " | course \(c)" }
            if let l = t.list { row += " | list \(l)" }
            if let l = t.ladder { row += " | ladder \(l)" }
            if t.repeatLabel != "Never" { row += " | repeats \(t.repeatLabel)" }
            if t.completed { row += " | done" }
            return row
        }.joined(separator: "\n")
    }

    public nonisolated static func offset(_ minutes: Int) -> String {
        if minutes == 0 { return "on time" }
        if minutes % 1440 == 0 { return "\(minutes / 1440)d" }
        if minutes % 60 == 0 { return "\(minutes / 60)h" }
        return "\(minutes)m"
    }

    // MARK: Transport

    private struct Turn { var text: String; var toolUses: [ToolUse]; var rawContent: [[String: Any]] }

    public enum Failure: LocalizedError {
        case noKey
        case http(Int, String)
        case badResponse(String)

        public var errorDescription: String? {
            switch self {
            case .noKey:
                "No API key yet. Add one in Settings - Assist."
            case .http(let code, let body):
                switch code {
                case 401, 403: "That API key was rejected. Check it in Settings - Assist."
                case 404: "That model isn't available on your key. Pick another in Settings."
                case 429: "Rate limited. Give it a minute."
                case 400 where body.contains("credit"):
                    "That account is out of credit."
                default: "Request failed (\(code)). \(Self.message(from: body))"
                }
            case .badResponse(let s):
                "Couldn't read the reply: \(s.prefix(200))"
            }
        }

        private static func message(from body: String) -> String {
            guard let data = body.data(using: .utf8),
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let err = root["error"] as? [String: Any],
                  let m = err["message"] as? String else { return String(body.prefix(200)) }
            return m
        }
    }

    private func callAPI(model: String) async throws -> Turn {
        let req = try AssistAPI.chatRequest(
            model: model,
            system: AssistTools.systemPrompt(now: .now, zone: snapshot.zone),
            tools: AssistTools.definitions,
            messages: wire,
            maxTokens: 16000,
            thinking: thinking,
            timeout: 300)

        let (data, response) = try await URLSession.shared.data(for: req)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0

        if code == 400, thinking,
           let text = String(data: data, encoding: .utf8), text.contains("thinking") {
            // This model won't take a thinking block. Drop it and retry once
            // rather than losing the whole message.
            thinking = false
            return try await callAPI(model: model)
        }
        guard code == 200 else {
            throw Failure.http(code, String(data: data, encoding: .utf8) ?? "")
        }
        guard let turn = AssistAPI.parseTurn(data) else {
            throw Failure.badResponse(String(data: data, encoding: .utf8) ?? "")
        }
        return Turn(text: turn.text,
                    toolUses: turn.uses.map {
                        ToolUse(id: $0.id, name: $0.name, input: $0.input)
                    },
                    rawContent: turn.rawContent)
    }

    // MARK: Persistence

    /// The thread as it is written to disk. Attachment bytes are dropped; the
    /// name and kind are enough to redraw the chip.
    public func exportThread() -> Data? {
        let stored = ThreadStore.StoredThread(lines: lines.map { line in
            ThreadStore.StoredLine(
                role: line.role == .you ? "you" : "assistant",
                text: line.text,
                attachments: line.attachments.map {
                    // The bytes go to disk here so the chip stays openable after
                    // the chat is saved; only the name travels in the thread.
                    .init(name: $0.name, summary: $0.summary, isPDF: $0.isPDF,
                          file: AttachmentStore.save($0))
                },
                steps: line.steps.map { .init(symbol: $0.symbol, label: $0.label) },
                changes: line.changes.map {
                    .init(id: $0.id.uuidString, ref: $0.ref, change: $0)
                },
                selected: line.selected.map(\.uuidString),
                question: line.question.map {
                    .init(question: $0.question, options: $0.options,
                          answered: $0.answered, toolUseID: $0.toolUseID)
                },
                appliedCount: line.appliedCount,
                isError: line.isError)
        })
        return try? JSONEncoder().encode(stored)
    }

    public func exportWire() -> Data? { ThreadStore.encode(wire: wire) }
    public var currentRefCounter: Int { refCounter }

    /// Puts a saved conversation back on screen and back in play.
    public func restore(thread: Data?, wire wireData: Data?, refCounter counter: Int) {
        wire = ThreadStore.decodeWire(wireData)
        refCounter = counter
        pendingAsk = nil
        stagedSlot = nil
        status = ""

        guard let thread,
              let stored = try? JSONDecoder().decode(ThreadStore.StoredThread.self, from: thread)
        else { lines = []; return }

        lines = stored.lines.map { row in
            var line = Line(role: row.role == "you" ? .you : .assistant)
            line.text = row.text
            line.attachments = row.attachments.map {
                AssistAttachment(kind: $0.isPDF ? .pdf(pages: 0) : .image(mediaType: "image/png"),
                                 name: $0.name, data: Data(), fileName: $0.file)
            }
            line.steps = row.steps.map { Step(symbol: $0.symbol, label: $0.label) }
            line.changes = row.changes.map { stored in
                var change = stored.change
                change.id = UUID(uuidString: stored.id) ?? UUID()
                change.ref = stored.ref
                return change
            }
            line.selected = Set(row.selected.compactMap(UUID.init(uuidString:)))
            line.appliedCount = row.appliedCount
            line.isError = row.isError
            if let q = row.question {
                var ask = Ask(question: q.question, options: q.options)
                ask.answered = q.answered
                ask.toolUseID = q.toolUseID ?? ""
                line.question = ask
            }
            return line
        }

        // A batch that was never saved is still live, so amendments keep working
        // after a relaunch rather than silently failing to find their row.
        if let i = lines.lastIndex(where: { !$0.changes.isEmpty && $0.appliedCount == nil }) {
            stagedSlot = i
        }
        // Same for a question he never got round to: the turn is still waiting
        // on it, so the options stay live rather than going quietly dead.
        if let ask = lines.last?.question, ask.answered == nil, !ask.toolUseID.isEmpty {
            pendingAsk = ask
        }
    }

    // MARK: Card state

    public func toggle(_ change: AssistChange, in line: Line) {
        guard let i = lines.firstIndex(where: { $0.id == line.id }) else { return }
        if lines[i].selected.contains(change.id) { lines[i].selected.remove(change.id) }
        else { lines[i].selected.insert(change.id) }
    }

    public func markApplied(_ count: Int, in line: Line) {
        guard let i = lines.firstIndex(where: { $0.id == line.id }) else { return }
        lines[i].appliedCount = count
        if stagedSlot == i { stagedSlot = nil }
    }

    #if DEBUG
    /// Fills the thread with a realistic exchange so the cards can be reviewed on
    /// the simulator without spending an API call. Never runs in a normal launch.
    /// A seam for the tests: a thread the app itself would only ever get back
    /// from the API, so the round trip through disk can be pinned down.
    func seedForTesting(_ rows: [Line]) { lines = rows }

    public func seedPreview() {
        lines = [
            Line(role: .you,
                 text: "",
                 attachments: [AssistAttachment(kind: .image(mediaType: "image/png"),
                                                name: "Screenshot", data: Data())]),
        ]
        var reply = Line(role: .assistant)
        reply.steps = [
            Step(symbol: "person.text.rectangle", label: "Read how you already work"),
            Step(symbol: "list.bullet", label: "Searched your tasks for \u{201C}Test\u{201D}"),
            Step(symbol: "square.and.pencil", label: "Drafted 2 changes"),
        ]
        reply.text = "NOVA 1NZ7 - your only course with a Test series, and Test 1 is still "
            + "open. Matched its usual 22:00 and the Quiz ladder."
        reply.changes = [
            AssistChange(kind: .createTask, group: "NOVA 1NZ7",
                         title: "NOVA 1NZ7 - Test 2", due: "2026-11-18T22:00",
                         course: "NOVA 1NZ7", ladder: "Quiz",
                         why: "follows Test 1; copied its time and ladder"),
            AssistChange(kind: .updateTask, group: "NOVA 1NZ7",
                         match: "NOVA 1NZ7 - Test 1", due: "2026-10-14T22:00",
                         why: "screenshot moves it two days later than you have it"),
        ]
        reply.selected = Set(reply.changes.map(\.id))
        lines.append(reply)

        var asked = Line(role: .assistant)
        asked.question = Ask(question: "Two courses have a \u{201C}Lab\u{201D} series. Which one is this?",
                             options: ["ORBIT-4Z07", "ROBOTICS 4QQ9"])
        lines.append(asked)
    }
    #endif

    public func discard(_ line: Line) {
        guard let i = lines.firstIndex(where: { $0.id == line.id }) else { return }
        lines[i].changes = []
        lines[i].selected = []
        if stagedSlot == i { stagedSlot = nil }
        lines[i].text = lines[i].text.isEmpty ? "Discarded." : lines[i].text + "\n\nDiscarded."
    }
}
