import Foundation
import Testing
@testable import RungCore

@Test func retryAfterRestart() throws {
    let t = Date(timeIntervalSince1970: 100)
    var ledger = SyncProgress()
    ledger.received.finish(at: t, failure: nil)
    ledger.sent.finish(at: t, failure: nil)
    ledger.received.finish(at: t + 2, failure: "offline")
    ledger.sent.finish(at: t + 3, failure: "quota")
    let data = try JSONEncoder().encode(ledger)
    var restored = try JSONDecoder().decode(SyncProgress.self, from: data)
    restored.sent.finish(at: t + 1, failure: nil)
    #expect(restored.sent.success == t)
    #expect(restored.problem == "Receive: offline\nSend: quota")
    restored.received.finish(at: t + 4, failure: nil)
    #expect(!restored.readyForResend)
    #expect(restored.problem == "Send: quota")
    restored.sent.finish(at: t + 5, failure: nil)
    #expect(restored.readyForResend)
    #expect(restored.sent.report(since: ledger.sent) == "Export observed. Check receipt on the other device.")
}
