import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import RungCore

@Test @MainActor func shareURLBoundary() throws {
    let link = try #require(URL(string: "https://example.org/sky?day=1"))
    #expect(ShareInput.webLink(link) == link.absoluteString)
    #expect(ShareInput.webLink(URL(fileURLWithPath: "/fixture/chart.pdf")) == nil)
    for text in ["example://sky", "https://reader@example.org/sky"] {
        let input = try #require(URL(string: text))
        #expect(ShareInput.webLink(input) == nil)
    }
}
