import Foundation
import Testing
@testable import RungCore

@Test @MainActor func discardInvalidPresetMinutes() {
    let t = TaskItem(title: "Check optics")
    var d = DueDraft(date: .now, ladderID: "Optics", ladderMinutes: [-1, 15, 15, 0])
    d.apply(to: t)
    #expect(t.reminderMinutes == [15, 0])
    d.ladderMinutes = [-5]
    d.apply(to: t)
    #expect(t.ladderID == nil)
}
