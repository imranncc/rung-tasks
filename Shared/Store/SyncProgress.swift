import Foundation

struct SyncProgress: Codable, Equatable {
    struct Lane: Codable, Equatable {
        var latest: Date?
        var success: Date?
        var failure: String?

        mutating func finish(at time: Date, failure message: String?) {
            if let latest, time < latest || (time == latest && failure != nil && message == nil) { return }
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

extension SyncProgress.Lane {
    func report(since prior: Self) -> String {
        if let failure { return "Export failed. " + failure }
        if success == prior.success { return "Waiting for an export confirmation." }
        return "Export observed. Check receipt on the other device."
    }
}

extension SyncProgress {
    static func acceptsImport(isImport: Bool, ended: Date?, success: Bool) -> Bool {
        isImport && ended != nil && success
    }
}
