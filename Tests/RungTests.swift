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

/// There is deliberately no per-task cap. iOS limits PENDING notifications to
/// 64 across the whole app, which NotificationScheduler handles with a rolling
/// window, so capping any single task was arbitrary and is gone.
@Test @MainActor func aTaskTakesAsManyRemindersAsTheDeadlineWarrants() {
    let t = TaskItem(title: "Uncapped", dueDate: .now.addingTimeInterval(86_400))
    t.triggers = (1...20).map { Trigger(minutesBefore: $0 * 60) }
    #expect(t.triggers.count == 20)
}
