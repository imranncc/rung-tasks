import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import RungCore

@Test @MainActor func privateShareError() throws {
    let details = [NSLocalizedDescriptionKey: "/fixture/chart.pdf"]
    let full = NSError(domain: NSCocoaErrorDomain, code: NSFileWriteOutOfSpaceError, userInfo: details)
    let other = NSError(domain: "Fixture", code: full.code, userInfo: details)
    #expect(ShareInput.storeFailure(full).contains("Free space"))
    #expect(ShareInput.storeFailure(other).contains("Open the app"))
    for error in [full, other] {
        #expect(!ShareInput.storeFailure(error).contains("chart.pdf"))
    }
}
