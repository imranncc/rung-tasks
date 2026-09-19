import Foundation

enum ShareInput {
    static func canStart(hasAttachments: Bool, note: String) -> Bool {
        hasAttachments || !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
