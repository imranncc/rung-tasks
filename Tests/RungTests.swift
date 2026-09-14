import Testing
import Foundation
@testable import RungCore

@Test func triggerRoundTripsRFC5545() {
    #expect(Trigger(rfc5545: "TRIGGER:-PT2880M")?.minutesBefore == 2880)
    #expect(Trigger(rfc5545: "TRIGGER:PT0S")?.minutesBefore == 0)
    #expect(Trigger(rfc5545: "-P1DT12H")?.minutesBefore == 2160)
    #expect(Trigger(rfc5545: "-PT1H30M")?.minutesBefore == 90)
    #expect(Trigger(minutesBefore: 1080).rfc5545 == "TRIGGER:-PT1080M")
    #expect(Trigger(minutesBefore: 0).rfc5545 == "TRIGGER:PT0S")
}

@Test func labelsMatchTickTickWording() {
    #expect(Trigger(minutesBefore: 0).label    == "On time")
    #expect(Trigger(minutesBefore: 60).label   == "1 hour early")
    #expect(Trigger(minutesBefore: 720).label  == "12 hours early")
    #expect(Trigger(minutesBefore: 1080).label == "18 hours early")
    #expect(Trigger(minutesBefore: 1440).label == "1 day early")
    #expect(Trigger(minutesBefore: 2880).label == "2 days early")
}
@Test func laddersMatchPresetOffsets() {
    let fixtures: [(String, [Int])] = [
        ("assignment",   [2880, 1440, 1080, 720, 60]),
        ("quiz",         [720, 480, 180, 60]),
        ("reflection",   [1800, 1440, 720, 480, 180]),
        ("presentation", [4320, 2880, 1440, 1080, 720]),
        ("longlead",     [7200, 4320, 1800, 480, 0]),
    ]
    for (id, minutes) in fixtures {
        let triggers = minutes.map(Trigger.init(minutesBefore:))
        #expect(Ladder.matching(triggers)?.id == id)
    }
}

@Test @MainActor func windowRespectsBudgetAndOrdersByFireDate() {
    let due = Date(timeIntervalSinceNow: 60 * 60 * 24 * 10)
    var tasks: [TaskItem] = []
    for i in 0..<40 {
        let t = TaskItem(title: "Task \(i)",
                         dueDate: due.addingTimeInterval(Double(i) * 3600))
        t.apply(.assignment)             // 5 reminders each = 200 candidates
        tasks.append(t)
    }
    let window = NotificationScheduler.window(from: tasks, budget: 60)
    #expect(window.count == 60)
    #expect(window == window.sorted { $0.fireDate < $1.fireDate })
    #expect(Set(window.map(\.identifier)).count == 60)   // no duplicate ids
}

@Test @MainActor func windowSkipsPastAndCompleted() {
    let past = TaskItem(title: "Gone", dueDate: Date(timeIntervalSinceNow: -86_400))
    past.apply(.assignment)
    let done = TaskItem(title: "Done", dueDate: Date(timeIntervalSinceNow: 86_400))
    done.apply(.quiz)
    done.isCompleted = true
    #expect(NotificationScheduler.window(from: [past]).isEmpty)
    #expect(NotificationScheduler.window(from: [done]).isEmpty)
}

/// There is deliberately no per-task cap. iOS limits PENDING notifications to
/// 64 across the whole app, which NotificationScheduler handles with a rolling
/// window, so capping any single task was arbitrary and is gone.
@Test @MainActor func aTaskTakesAsManyRemindersAsTheDeadlineWarrants() {
    let t = TaskItem(title: "Uncapped", dueDate: .now.addingTimeInterval(86_400))
    t.triggers = (1...20).map { Trigger(minutesBefore: $0 * 60) }
    #expect(t.triggers.count == 20)
}

@Test func dateRecognitionStripsTrailingDate() {
    let r = DateRecognition.parse("NOVA - Quiz 7 friday 10pm")
    #expect(r.cleanedTitle == "NOVA - Quiz 7")
    #expect(r.date != nil)
}

@Test func dateRecognitionLeavesMidSentenceNumbersAlone() {
    let r = DateRecognition.parse("Lab 3 Report")
    #expect(r.cleanedTitle == "Lab 3 Report")
}
