import Foundation
import Testing
@testable import RungCore

@Test @MainActor func distinguishCourseFromWork() {
    let row = TaskItem(title: "Observatory - Align mirror")
    #expect(NotificationScheduler.split(for: row).work == row.title)
    let tag = Tag(name: "Observatory")
    row.tags = [tag]
    let split = NotificationScheduler.split(for: row)
    #expect(split.course == "Observatory")
    #expect(split.work == "Align mirror")
    #expect(NotificationScheduler.displayTitle(for: row) == "Observatory - Align mirror")
    row.title = "Read chapters 8 - 9"
    #expect(NotificationScheduler.split(for: row).course == nil)
}
