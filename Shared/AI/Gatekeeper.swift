import Foundation

/// Decides whether a message is this app's business before the expensive model
/// ever sees it.
///
/// The key is his, it syncs to every device he signs into, and the chat will
/// answer anything you put in it - which makes it a free general assistant on
/// his tab. So a new message gets a two-token look from the cheapest model
/// first. A refusal costs a fraction of a cent; the tool loop it prevents costs
/// thousands of times that.
@MainActor
public enum Gatekeeper {

    public enum Verdict: Sendable, Equatable {
        case allowed
        /// Carries the line to put in the thread.
        case refused(String)
    }

    /// Deliberately not the model chosen in Settings. The doorman is never the
    /// expensive one.
    public static let model = "claude-haiku-4-5-20251001"

    public static let refusal =
        "That is not something I file. I handle deadlines, reminders and course "
        + "schedules - when work is due, not the work itself."

    static func rules(correcting: Bool) -> String {
        base + (correcting ? onScreen : "")
    }

    /// Said only when a batch is waiting for approval. Without it a reply like
    /// "make those 18 hours" reads as noise and gets turned away.
    static let onScreen = """


    A batch of proposed changes is on screen waiting for his approval right now, \
    so a short reply that adjusts dates, times, reminders, titles or particular \
    rows is a correction to that batch. ALLOW those.
    """

    static let base = """
    You are the doorman for Rung, a deadlines app. It files tasks, deadlines, \
    reminders, courses and class schedules, and answers questions about what is \
    already in it.

    ALLOW anything that puts something in the app, changes something already in \
    it, or asks about what is in it: assignments, exams, labs, lectures, \
    appointments, due dates, reminder timings, recurring events, course outlines \
    and term schedules, screenshots of announcements or portal pages, and \
    questions like "what is due this week".

    REFUSE anything using this as a general assistant: homework or exam \
    questions, explaining a concept, writing code or essays, translation, \
    research, small talk. A photo of a problem set is a REFUSE even though it is \
    coursework - the app files when work is due, it does not do the work.

    When it is genuinely a toss-up, ALLOW. A schedule turned away costs him more \
    than a stray sentence let through.

    Reply with one word: ALLOW or REFUSE.
    """

    /// - Parameter correcting: true when a batch is already on screen. A reply
    ///   at that point is him editing those rows, so it needs no screening.
    public static func check(text: String,
                             attachments: [AssistAttachment],
                             correcting: Bool) async -> Verdict {
        if text.isEmpty && attachments.isEmpty { return .allowed }

        // A document handed to a deadlines app is a course outline in almost
        // every case, and running a hundred pages past the doorman would cost
        // more than the door is worth.
        if attachments.contains(where: \.isPDF) { return .allowed }

        guard AssistSettings.hasKey else {
            // No key at all is the engine's error to report, not the doorman's.
            return .allowed
        }

        var blocks: [[String: Any]] = attachments.map(\.contentBlock)
        blocks.append(["type": "text",
                       "text": text.isEmpty ? "(no message, just the attachment)" : text])

        guard let req = try? AssistAPI.chatRequest(
            model: model,
            system: rules(correcting: correcting),
            tools: [],
            messages: [["role": "user", "content": blocks]],
            maxTokens: 16,
            thinking: false,
            timeout: 30) else { return .allowed }

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let reply = AssistAPI.parseText(data) else {
                return .allowed
            }
            return verdict(from: reply)
        } catch {
            // A doorman that locks him out when the network hiccups is worse
            // than one who misses someone.
            return .allowed
        }
    }

    /// Only an explicit refusal closes the door. Anything unreadable is a fault
    /// at our end, and he should not pay for it by being turned away.
    static func verdict(from reply: String) -> Verdict {
        reply.uppercased().contains("REFUSE") ? .refused(refusal) : .allowed
    }
}
