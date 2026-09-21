import Foundation
import SwiftData
import Testing
import UserNotifications
import CloudKit
import SQLite3
@testable import RungCore

@Test @MainActor func requestConflict() throws {
    let now = Date(timeIntervalSince1970: 100)
    func make(_ uid: String) -> TaskItem {
        let t = TaskItem(title: "Lens", dueDate: now + 1000)
        t.uid = uid
        t.triggers = [.onTime]
        return t
    }
    let a = make("a")
    let rows = [a,a,make("b"),make("b"),make("bad~id"),make("")]
    let items = NotificationScheduler.window(from: rows, now: now)
    #expect(items.map(\.identifier) == ["a~0"])
}
