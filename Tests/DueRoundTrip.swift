import Foundation
import Testing
@testable import RungCore

@Test @MainActor func customPresetSurvivesEditing() {
    let task = TaskItem(title: "Open dome")
    let draft = DueDraft(date: .now, ladderID: "Night shift", ladderMinutes: [15, 90], repeatRule: .weekly)
    draft.apply(to: task)
    let reopened = DueDraft.from(task)
    #expect(reopened.ladderID == "Night shift")
    #expect(reopened.ladderMinutes == [90, 15])
    #expect(reopened.repeatRule == .weekly)
    let old = reopened
    task.apply(Ladder.quiz)
    old.apply(to: task, includingReminders: false)
    #expect(task.ladderID == Ladder.quiz.name)
}
