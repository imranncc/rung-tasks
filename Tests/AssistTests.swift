import Testing
import Foundation
@testable import RungCore

/// The assistant's output lands on real deadlines, so the parsing between its
/// JSON and the store is worth pinning down. These run in `swift test`, no
/// simulator and no API key.

private let toronto = TimeZone(identifier: "America/Toronto")!

@Test func wallClockDatesParseInTheUsersZone() throws {
    let d = AssistChange.date(from: "2026-09-25T23:59", zone: toronto)
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = toronto
    let parts = cal.dateComponents([.year, .month, .day, .hour, .minute], from: try #require(d))
    #expect(parts.year == 2026)
    #expect(parts.month == 9)
    #expect(parts.day == 25)
    #expect(parts.hour == 23)
    #expect(parts.minute == 59)
}

@Test func aBareDateMeansEndOfDay() throws {
    // A syllabus row that says only "Oct 14" is a deadline, not a midnight alarm.
    let d = AssistChange.date(from: "2026-10-14", zone: toronto)
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = toronto
    let parts = cal.dateComponents([.hour, .minute], from: try #require(d))
    #expect(parts.hour == 23)
    #expect(parts.minute == 59)
}

@Test func unparseableDatesComeBackNilRatherThanNow() {
    #expect(AssistChange.date(from: "sometime in late October") == nil)
    #expect(AssistChange.date(from: "") == nil)
    #expect(AssistChange.date(from: nil) == nil)
}

@Test func decodesTheToolPayloadIncludingRenamedKeys() throws {
    let json = """
    {"kind":"create_task","group":"NOVA 1NZ7","title":"NOVA 1NZ7 - Tutorial",
     "due":"2026-09-17T10:30","all_day":false,"course":"NOVA 1NZ7",
     "ladder":"Quiz","repeat":"weekly","priority":3,
     "why":"weekly tutorial from the outline"}
    """
    let change = try JSONDecoder().decode(AssistChange.self, from: Data(json.utf8))
    #expect(change.kind == .createTask)
    #expect(change.group == "NOVA 1NZ7")
    #expect(change.allDay == false)
    #expect(change.repeatValue == .weekly)
    #expect(change.priority == 3)
    #expect(change.isTask)
}

@Test func everyNRepeatSurvivesTheRoundTrip() throws {
    let json = #"{"kind":"create_task","repeat":"every:2:week","why":"biweekly lab"}"#
    let change = try JSONDecoder().decode(AssistChange.self, from: Data(json.utf8))
    #expect(change.repeatValue == .every(2, .week))
    #expect(change.repeatValue.label == "Every 2 weeks")
}

@Test func anUnknownRepeatDegradesToNeverInsteadOfThrowing() throws {
    let json = #"{"kind":"create_task","repeat":"every other thursday","why":"x"}"#
    let change = try JSONDecoder().decode(AssistChange.self, from: Data(json.utf8))
    #expect(change.repeatValue == .never)
}

@Test func explicitRemindersBeatANamedLadder() {
    let ladders = ["Quiz": [2880, 1440, 60]]
    let change = AssistChange(kind: .createTask, ladder: "Quiz", reminders: [60, 15])
    #expect(ReminderResolver.minutes(for: change, ladders: ladders) == [60, 15])
}

@Test func aNamedLadderResolvesToItsOffsetsFurthestOutFirst() {
    let ladders = ["Quiz": [60, 2880, 1440]]
    let change = AssistChange(kind: .createTask, ladder: "Quiz")
    #expect(ReminderResolver.minutes(for: change, ladders: ladders) == [2880, 1440, 60])
}

@Test func anUnknownLadderNameYieldsNoRemindersRatherThanAWrongOne() {
    let change = AssistChange(kind: .createTask, ladder: "Viva Voce")
    #expect(ReminderResolver.minutes(for: change, ladders: ["Quiz": [60]]).isEmpty)
}

@Test func duplicateRemindersCollapse() {
    let change = AssistChange(kind: .createTask, reminders: [1440, 1440, 60])
    #expect(ReminderResolver.minutes(for: change, ladders: [:]) == [1440, 60])
}

@Test func offsetsReadTheWayTheLadderRowsDo() {
    #expect(AssistEngine.offset(0)    == "on time")
    #expect(AssistEngine.offset(60)   == "1h")
    #expect(AssistEngine.offset(1440) == "1d")
    #expect(AssistEngine.offset(2880) == "2d")
    #expect(AssistEngine.offset(90)   == "90m")
}

@Test func attachmentsAreTypedFromTheirBytesNotTheirName() {
    let png = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
    let a = AssistAttachment.make(data: png, name: "whatever.txt")
    #expect(a?.kind == .image(mediaType: "image/png"))

    let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00])
    #expect(AssistAttachment.make(data: jpeg, name: "x")?.kind == .image(mediaType: "image/jpeg"))

    let junk = Data([0x00, 0x01, 0x02, 0x03, 0x04])
    #expect(AssistAttachment.make(data: junk, name: "x") == nil)
}

@Test func aPDFIsRecognisedAndSentAsADocumentBlock() throws {
    // Smallest thing that still begins %PDF; page count comes back 0 without a
    // real body, which is exactly what the "couldn't open it" guard looks for.
    let pdf = Data("%PDF-1.4\n".utf8)
    let a = try #require(AssistAttachment.make(data: pdf, name: "outline"))
    #expect(a.isPDF)
    let block = a.contentBlock
    #expect(block["type"] as? String == "document")
    let source = block["source"] as? [String: Any]
    #expect(source?["media_type"] as? String == "application/pdf")
}



// MARK: Reading his habits off his own tasks

/// This is what replaces telling the assistant anything. If these are wrong it
/// guesses, and guessing is the failure mode he actually cares about.
private func item(_ title: String, _ iso: String?, ladder: String? = nil,
                  course: String? = nil, list: String? = nil,
                  done: Bool = false) -> AssistSnapshot.Item {
    .init(title: title, due: AssistChange.date(from: iso, zone: toronto),
          ladder: ladder, course: course, list: list,
          repeatLabel: "Never", completed: done)
}

@Test func aNumberedItemGivesUpItsSeriesName() {
    #expect(ContextProfile.seriesName(of: "NOVA 1NZ7 - Quiz 5") == "Quiz")
    #expect(ContextProfile.seriesName(of: "NOVA 1NZ7 - Test 2") == "Test")
    #expect(ContextProfile.seriesName(of: "ORBIT-4Z07 - Problem Set 11") == "Problem Set")
}

@Test func titlesThatArentASeriesDontInventOne() {
    // No trailing number, so there is no series to speak of.
    #expect(ContextProfile.seriesName(of: "ORBIT-4Z07 - Lab 2 Report") == nil)
    #expect(ContextProfile.seriesName(of: "NOVA 1NZ7 - Final Exam") == nil)
    // No separator at all.
    #expect(ContextProfile.seriesName(of: "Renew passport") == nil)
}

@Test func aCourseProfileIsBuiltFromWhatHeAlreadyDid() throws {
    let tasks = [
        item("NOVA 1NZ7 - Test 1", "2026-10-14T22:00", ladder: "Quiz",
             course: "NOVA 1NZ7", list: "Inbox"),
        item("NOVA 1NZ7 - Quiz 4", "2026-09-30T22:00", ladder: "Quiz",
             course: "NOVA 1NZ7", list: "Inbox"),
        item("NOVA 1NZ7 - Essay", "2026-11-03T23:59", ladder: "Assignment / Test",
             course: "NOVA 1NZ7", list: "Inbox"),
        item("ROBOTICS 4QQ9 - Lab 1", "2026-10-02T23:59", ladder: "Assignment / Test",
             course: "ROBOTICS 4QQ9", list: "Inbox"),
    ]
    let profiles = ContextProfile.profiles(from: tasks, zone: toronto)
    #expect(profiles.count == 2)

    let NOVA = try #require(profiles.first { $0.course == "NOVA 1NZ7" })
    #expect(NOVA.openCount == 3)
    // Quiz twice, Assignment once - most-used first is the whole point.
    #expect(NOVA.ladders.first?.value == "Quiz")
    #expect(NOVA.ladders.first?.count == 2)
    // 22:00 twice beats 23:59 once, so a new NOVA item should land at 22:00.
    #expect(NOVA.dueTimes.first?.value == "22:00")
    #expect(NOVA.series.contains { $0.value == "Test" })
    #expect(NOVA.series.contains { $0.value == "Quiz" })
}

@Test func profilesAreOrderedByHowLiveTheCourseIs() {
    let tasks = [
        item("A - Quiz 1", "2026-10-01T22:00", course: "A"),
        item("B - Quiz 1", "2026-10-01T22:00", course: "B"),
        item("B - Quiz 2", "2026-10-08T22:00", course: "B"),
    ]
    #expect(ContextProfile.profiles(from: tasks, zone: toronto).first?.course == "B")
}

@Test func completedWorkStillShapesThePatternButNotTheOpenCount() {
    let tasks = [
        item("A - Quiz 1", "2026-09-01T22:00", ladder: "Quiz", course: "A", done: true),
        item("A - Quiz 2", "2026-10-01T22:00", ladder: "Quiz", course: "A"),
    ]
    let p = ContextProfile.profiles(from: tasks, zone: toronto)[0]
    #expect(p.openCount == 1)
    #expect(p.totalCount == 2)
    #expect(p.ladders.first?.count == 2)
}

@Test func tasksWithNoCourseAreStillReadableInAggregate() {
    let tasks = [
        item("Renew passport", "2026-10-01T23:59", ladder: "Long lead"),
        item("A - Quiz 1", "2026-10-01T22:00", ladder: "Quiz", course: "A"),
    ]
    #expect(ContextProfile.profiles(from: tasks, zone: toronto).count == 1)
    let all = ContextProfile.overall(from: tasks, zone: toronto)
    #expect(all.totalCount == 2)
    #expect(all.ladders.count == 2)
}

@Test func theDescriptionCarriesCountsSoAPatternBeatsAOneOff() {
    let tasks = [
        item("A - Quiz 1", "2026-10-01T22:00", ladder: "Quiz", course: "A"),
        item("A - Quiz 2", "2026-10-08T22:00", ladder: "Quiz", course: "A"),
        item("A - Essay", "2026-10-09T23:59", ladder: "Assignment / Test", course: "A"),
    ]
    let text = ContextProfile.describe(ContextProfile.profiles(from: tasks, zone: toronto)[0])
    #expect(text.contains("Quiz x2"))
    #expect(text.contains("22:00 x2"))
    #expect(text.contains("\"A - Quiz 2\""))
}

@Test func tiedCountsOrderStablySoTheModelSeesTheSameThingTwice() {
    let once = ContextProfile.tally(["b", "a"])
    #expect(once.map(\.value) == ["a", "b"])
}

// MARK: Correcting a staged row before it is saved

/// He replies while the card is still up: "give Test 1 more reminders, and that
/// course was online so those are too low." The correction has to land on the
/// row that is already there without disturbing anything else on it.

@Test func amendingOneFieldLeavesTheRestAlone() {
    var c = AssistChange(kind: .createTask, title: "NOVA 1NZ7 - Test 1",
                         notes: "Room LAB 102", due: "2026-10-14T22:00",
                         course: "NOVA 1NZ7", ladder: "Quiz",
                         why: "from the screenshot")
    let touched = c.amend(with: ["due": "2026-10-16T22:00"])
    #expect(touched == ["date"])
    #expect(c.due == "2026-10-16T22:00")
    #expect(c.notes == "Room LAB 102")
    #expect(c.ladder == "Quiz")
    #expect(c.title == "NOVA 1NZ7 - Test 1")
}

@Test func namingALadderClearsExplicitOffsetsSoItActuallyTakesEffect() {
    // Otherwise ReminderResolver keeps preferring the old explicit list and the
    // ladder he asked for silently does nothing.
    var c = AssistChange(kind: .createTask, ladder: "Quiz", reminders: [60, 15])
    let touched = c.amend(with: ["ladder": "Presentation"])
    #expect(touched == ["ladder"])
    #expect(c.ladder == "Presentation")
    #expect(c.reminders == nil)
    #expect(ReminderResolver.minutes(for: c, ladders: ["Presentation": [4320, 2880, 1440]])
            == [4320, 2880, 1440])
}

@Test func spellingOutOffsetsOverridesTheLadder() {
    // "a week before, 5 days, 3 days, 2 days, 1 day, then 12, 8, 3 and 1 hours"
    var c = AssistChange(kind: .createTask, ladder: "Quiz")
    let mins = [10080, 7200, 4320, 2880, 1440, 720, 480, 180, 60]
    let touched = c.amend(with: ["reminders": mins])
    #expect(touched == ["reminders"])
    #expect(ReminderResolver.minutes(for: c, ladders: ["Quiz": [720, 480, 180, 60]]) == mins)
}

@Test func anEmptyReminderListIsIgnoredRatherThanWipingThem() {
    var c = AssistChange(kind: .createTask, reminders: [1440, 60])
    let touched = c.amend(with: ["reminders": [Int]()])
    #expect(touched.isEmpty)
    #expect(c.reminders == [1440, 60])
}

@Test func severalFieldsAtOnceAreAllReported() {
    var c = AssistChange(kind: .createTask, title: "A - Test 1")
    let touched = c.amend(with: ["title": "A - Midterm 1",
                                 "due": "2026-11-09T22:00",
                                 "repeat": "never",
                                 "why": "renamed to match the outline"])
    #expect(Set(touched) == Set(["title", "date", "repeat"]))
    #expect(c.why == "renamed to match the outline")
}

@Test func rewritingOnlyTheReasonIsNotCountedAsAChange() {
    // The card would otherwise claim it edited something it didn't.
    var c = AssistChange(kind: .createTask, title: "A - Test 1", why: "old")
    #expect(c.amend(with: ["why": "new"]).isEmpty)
    #expect(c.why == "new")
}

@Test func anEmptyAmendmentTouchesNothing() {
    var c = AssistChange(kind: .createTask, title: "A - Test 1")
    #expect(c.amend(with: [:]).isEmpty)
    #expect(c.title == "A - Test 1")
}


// MARK: Keeping a conversation

/// The chat used to die with the sheet. These pin down the round trip through
/// disk, because the failure mode is silent: you come back and it is just gone.
@MainActor
struct ThreadPersistence {

    @Test func aThreadComesBackTheWayItWentIn() throws {
        let engine = AssistEngine()
        engine.seedPreview()
        let thread = try #require(engine.exportThread())

        let reopened = AssistEngine()
        reopened.restore(thread: thread,
                         wire: engine.exportWire(),
                         refCounter: engine.currentRefCounter)

        #expect(reopened.lines.count == engine.lines.count)
        #expect(reopened.lines[1].text == engine.lines[1].text)
        #expect(reopened.lines[1].steps.map(\.label) == engine.lines[1].steps.map(\.label))
        #expect(reopened.lines[1].changes.map(\.title) == engine.lines[1].changes.map(\.title))
        #expect(reopened.lines.last?.question?.options == ["ORBIT-4Z07", "ROBOTICS 4QQ9"])
    }

    @Test func tickedRowsStayTickedSoAReopenedBatchSavesTheSameThings() throws {
        let engine = AssistEngine()
        engine.seedPreview()
        let reopened = AssistEngine()
        reopened.restore(thread: try #require(engine.exportThread()), wire: nil, refCounter: 0)

        let line = try #require(reopened.lines.first { !$0.changes.isEmpty })
        #expect(!line.changes.isEmpty)
        #expect(line.selected == Set(line.changes.map(\.id)))
    }

    @Test func aScreenshotLeavesItsNameBehindButNotItsBytes() throws {
        let engine = AssistEngine()
        engine.seedPreview()
        let reopened = AssistEngine()
        reopened.restore(thread: try #require(engine.exportThread()), wire: nil, refCounter: 0)

        let chip = try #require(reopened.lines.first?.attachments.first)
        #expect(chip.name == "Screenshot")
        #expect(chip.data.isEmpty)
    }

    @Test func aQuestionThatOutlivesARelaunchKeepsWhatItNeedsToBeAnswered() throws {
        let engine = AssistEngine()
        var ask = AssistEngine.Ask(question: "Which Lab is this?", options: ["4Z07", "4QQ9"])
        ask.toolUseID = "toolu_01ABC"
        var line = AssistEngine.Line(role: .assistant)
        line.question = ask
        engine.seedForTesting([line])

        let reopened = AssistEngine()
        reopened.restore(thread: try #require(engine.exportThread()), wire: nil, refCounter: 0)
        #expect(reopened.lines.last?.question?.toolUseID == "toolu_01ABC")
    }

    @Test func restoringNothingLeavesACleanSlateRatherThanHalfAChat() {
        let engine = AssistEngine()
        engine.seedPreview()
        engine.restore(thread: nil, wire: nil, refCounter: 0)
        #expect(engine.isEmpty)
    }

    @Test func attachmentBytesAreLeftBehindSoAChatCanSync() throws {
        let wire: [[String: Any]] = [[
            "role": "user",
            "content": [["type": "image",
                         "source": ["type": "base64",
                                    "media_type": "image/png",
                                    "data": "QUJDREVG"]],
                        ["type": "text", "text": "the announcement"]]]]
        let encoded = try #require(ThreadStore.encode(wire: ThreadStore.sanitize(wire: wire)))
        let json = String(decoding: encoded, as: UTF8.self)
        #expect(!json.contains("QUJDREVG"))
        #expect(json.contains("the announcement"))
        #expect(ThreadStore.decodeWire(encoded).count == 1)
    }

    @Test func aChatIsNamedAfterTheFirstThingHeSaid() {
        #expect(ThreadStore.title(from: "  ") == "New chat")
        #expect(ThreadStore.title(from: "4Z07 lab report moved\nand more") == "4Z07 lab report moved")
        let long = ThreadStore.title(from: String(repeating: "deadline ", count: 12))
        #expect(long.count <= 48)
        #expect(long.hasSuffix("\u{2026}"))
    }
}


// MARK: The doorman

/// His key, his bill. The chat should not double as a free homework service,
/// but the screening must never be what stops a course outline getting filed.
@MainActor
struct GatekeeperTests {

    @Test func onlyAnExplicitRefusalClosesTheDoor() {
        #expect(Gatekeeper.verdict(from: "REFUSE") != .allowed)
        #expect(Gatekeeper.verdict(from: "refuse.") != .allowed)
        #expect(Gatekeeper.verdict(from: "ALLOW") == .allowed)
        #expect(Gatekeeper.verdict(from: "") == .allowed)
        #expect(Gatekeeper.verdict(from: "{\"error\":\"overloaded\"}") == .allowed)
    }

    /// Screening still happens while a batch is up - otherwise anyone could
    /// stage one trivial thing and then chat through the open door - but the
    /// doorman is told, so "make those 18 hours" is not mistaken for noise.
    @Test func aBatchOnScreenIsExplainedToTheDoormanRatherThanSkippingIt() {
        #expect(Gatekeeper.rules(correcting: true).contains("on screen"))
        #expect(!Gatekeeper.rules(correcting: false).contains("on screen"))
        #expect(Gatekeeper.rules(correcting: true).hasPrefix(Gatekeeper.base))
    }

    @Test func aPDFGoesStraightThroughRatherThanPayingToReadIt() async {
        let pdf = AssistAttachment(kind: .pdf(pages: 40), name: "Outline", data: Data())
        let v = await Gatekeeper.check(text: "", attachments: [pdf], correcting: false)
        #expect(v == .allowed)
    }

    @Test func anEmptyMessageIsNotWorthACall() async {
        let v = await Gatekeeper.check(text: "", attachments: [], correcting: false)
        #expect(v == .allowed)
    }

    @Test func theRefusalSaysWhatTheAppIsFor() {
        guard case .refused(let line) = Gatekeeper.verdict(from: "REFUSE") else {
            Issue.record("expected a refusal"); return
        }
        #expect(line.lowercased().contains("deadlines"))
        #expect(!line.isEmpty)
    }
}
