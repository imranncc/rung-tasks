import Foundation

enum ShareInput {
    enum Batch { case empty, incomplete, ready }

    static func batch(offered: Int, readable: Int) -> Batch {
        guard readable > 0, readable <= offered else { return .empty }
        return readable == offered ? .ready : .incomplete
    }

    static func canStart(hasAttachments: Bool, note: String) -> Bool {
        hasAttachments || !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
