import Foundation
import Testing
@testable import RungCore

@Test @MainActor func oneSheetPerWidgetRequest() throws {
    let domain = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    for _ in 0..<2 {
        defaults.set(true, forKey: RungStore.widgetWantsAddKey)
        let first = RungStore.takeWidgetAdd(from: defaults)
        let second = RungStore.takeWidgetAdd(from: defaults)
        #expect(first && !second)
    }
}
