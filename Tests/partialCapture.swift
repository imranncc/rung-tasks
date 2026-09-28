import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import RungCore

@Test @MainActor func partialCapture() throws {
    #expect(ShareInput.batch(offered: 3, readable: 3) == .ready)
    #expect(ShareInput.batch(offered: 3, readable: 2) == .incomplete)
    #expect(ShareInput.batch(offered: 3, readable: 0) == .empty)
    #expect(ShareInput.batch(offered: 1, readable: 2) == .empty)
    #expect(ShareInput.batch(offered: 0, readable: 0) == .empty)
}
