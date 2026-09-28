import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import RungCore

@Test @MainActor func resendCollision() throws {
    let a = TaskItem(title: "Lens"), b = TaskItem(title: "Lens")
    a.uid = "lens"
    b.isCompleted = true
    let stamp = a.modifiedAt
    #expect(CloudSync.resendBlock([]) != nil)
    for key in ["", " ", " lens", "lens~0", "lens"] {
        b.uid = key
        #expect(CloudSync.resendBlock([a, b]) != nil)
    }
    b.uid = "lens-2"
    #expect(CloudSync.resendBlock([a, b]) == nil)
    #expect(a.modifiedAt == stamp)
}
