import Foundation

struct SyncProgress: Codable, Equatable {
    struct Lane: Codable, Equatable {
        var latest: Date?
        var success: Date?
        var failure: String?

        mutating func finish(at time: Date, failure message: String?) {
            if let latest, time < latest { return }
            latest = time
            failure = message
            if message == nil { success = time }
        }
    }

    var received = Lane()
    var sent = Lane()
    var problem: String? {
        let messages = [received.failure.map { "Receive: " + $0 }, sent.failure.map { "Send: " + $0 }]
            .compactMap { $0 }
        return messages.isEmpty ? nil : messages.joined(separator: "\n")
    }
}

extension SyncProgress {
    var readyForResend: Bool { received.success != nil && problem == nil }
}
