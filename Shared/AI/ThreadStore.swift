import Foundation

/// How a conversation is written to disk.
///
/// Deliberately a separate shape from the live types: the on-screen model holds
/// image bytes and UUIDs that have no business being persisted, and pinning the
/// storage format here means the live types stay free to change.
public enum ThreadStore {

    public struct StoredAttachment: Codable {
        public var name: String
        public var summary: String
        public var isPDF: Bool
        /// Where the bytes went. Nil for threads written before attachments
        /// were kept, which show the chip but cannot open it.
        public var file: String?
    }

    public struct StoredStep: Codable {
        public var symbol: String
        public var label: String
    }

    public struct StoredAsk: Codable {
        public var question: String
        public var options: [String]
        public var answered: String?
        /// The tool_use this card is answering. Without it a question that
        /// outlives a relaunch becomes a dead card: it still looks tappable and
        /// nothing happens.
        public var toolUseID: String?
    }

    /// The change plus the two fields its own Codable leaves out, because the
    /// model must never set them but we very much need them back.
    public struct StoredChange: Codable {
        public var id: String
        public var ref: String
        public var change: AssistChange
    }

    public struct StoredLine: Codable {
        public var role: String
        public var text: String
        public var attachments: [StoredAttachment]
        public var steps: [StoredStep]
        public var changes: [StoredChange]
        public var selected: [String]
        public var question: StoredAsk?
        public var appliedCount: Int?
        public var isError: Bool
    }

    public struct StoredThread: Codable {
        public var lines: [StoredLine]
    }

    // MARK: Wire

    /// Strips attachment bytes out of the raw exchange, leaving a note in their
    /// place. A resumed chat can't re-read the screenshot, but by then the model
    /// has already written what it saw into the thread - and this is the
    /// difference between a conversation that syncs and one that doesn't.
    public static func sanitize(wire: [[String: Any]]) -> [[String: Any]] {
        wire.map { message in
            var message = message
            guard let blocks = message["content"] as? [[String: Any]] else { return message }
            message["content"] = blocks.map { block -> [String: Any] in
                switch block["type"] as? String {
                case "tool_result":
                    var result = block
                    if let nested = block["content"] as? [[String: Any]] {
                        result["content"] = sanitize(wire: [["content": nested]]).first?["content"]
                    }
                    return result
                case "image", "image_url", "input_image":
                    return ["type": "text", "text": "[image the user attached earlier]"]
                case "document", "input_file":
                    return ["type": "text", "text": "[PDF the user attached earlier]"]
                default:
                    return block
                }
            }
            return message
        }
    }

    public static func encode(wire: [[String: Any]]) -> Data? {
        let clean = sanitize(wire: wire)
        guard JSONSerialization.isValidJSONObject(clean) else { return nil }
        return try? JSONSerialization.data(withJSONObject: clean)
    }

    public static func decodeWire(_ data: Data?) -> [[String: Any]] {
        guard let data,
              let any = try? JSONSerialization.jsonObject(with: data),
              let rows = any as? [[String: Any]] else { return [] }
        return sanitize(wire: rows)
    }

    /// A readable first line for the history list.
    public static func title(from text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "New chat" }
        let firstLine = trimmed.split(separator: "\n").first.map(String.init) ?? trimmed
        return firstLine.count <= 48 ? firstLine
            : String(firstLine.prefix(47)).trimmingCharacters(in: .whitespaces) + "\u{2026}"
    }
}
