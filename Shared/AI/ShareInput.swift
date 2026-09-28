import Foundation

enum ShareInput {
    static func webLink(_ url: URL) -> String? {
        guard let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil else { return nil }
        return url.absoluteString
    }

    static func storeFailure(_ error: Error) -> String {
        let issue = error as NSError
        if issue.domain == NSCocoaErrorDomain && issue.code == NSFileWriteOutOfSpaceError {
            return "Storage is full. Free space before trying again."
        }
        return "Open the app to check storage, then share again."
    }

    enum Batch { case empty, incomplete, ready }

    static func batch(offered: Int, readable: Int) -> Batch {
        guard readable > 0, readable <= offered else { return .empty }
        return readable == offered ? .ready : .incomplete
    }

    static func canStart(hasAttachments: Bool, note: String) -> Bool {
        hasAttachments || !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
