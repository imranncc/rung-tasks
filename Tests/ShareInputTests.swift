import Testing
@testable import RungCore

@Test func rejectEmptyShare() {
    #expect(!ShareInput.canStart(hasAttachments: false, note: ""))
    #expect(!ShareInput.canStart(hasAttachments: false, note: " \t\n "))
    #expect(ShareInput.canStart(hasAttachments: false, note: "Align lens"))
    #expect(ShareInput.canStart(hasAttachments: true, note: ""))
}
