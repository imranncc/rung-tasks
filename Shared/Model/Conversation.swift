import Foundation
import SwiftData

/// A saved Assist conversation.
///
/// The chat used to live entirely inside the sheet, so closing it threw the
/// whole thing away - including a batch you hadn't saved yet. This keeps both
/// the thread you read and the raw exchange the model needs to carry on.
@Model
public final class Conversation {
    public var id: String = UUID().uuidString
    /// Taken from the first thing you said, so the history list is scannable.
    public var title: String = ""
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    /// The rendered thread: what you see when you reopen it.
    public var threadData: Data?
    /// The raw API messages, with attachment bytes stripped, so a resumed chat
    /// keeps its tool_use and thinking blocks intact without dragging a few
    /// megabytes of screenshots through CloudKit.
    public var wireData: Data?
    /// Where the "c1, c2" refs had got to, so amendments still resolve.
    public var refCounter: Int = 0

    public init(title: String = "New chat") {
        self.title = title
    }

    public var displayTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "New chat" : title
    }
}
