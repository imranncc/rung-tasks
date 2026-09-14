import Testing
import Foundation
import SwiftData
@testable import RungCore

/// A course posts the time for a progress meeting about a week out, on Avenue,
/// where it is easy to miss. The point of the question is to arrive while there
/// is still room to chase it - so what these pin down is *when* it is asked, and
/// that it stops the moment it has been answered.
@Suite(.serialized)
struct ScheduleAskTests {

    private let toronto = TimeZone(identifier: "America/Toronto")!

    private func cal() -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = toronto
        return c
    }

    private func daysBetween(_ a: Date, _ b: Date) -> Int {
        let c = cal()
        return c.dateComponents([.day], from: c.startOfDay(for: a), to: c.startOfDay(for: b)).day ?? -1
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 23, _ min: Int = 59) -> Date {
        cal().date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    private func awaiting(_ due: Date?, days: Int = 7, allDay: Bool = true) -> TaskItem {
        let task = TaskItem(title: "Graded meeting round 1", dueDate: due)
        task.timeZoneID = toronto.identifier
        task.isAllDay = allDay
        task.awaitsSchedule = true
        task.scheduleAskDays = days
        return task
    }

    // MARK: When it asks

    @Test("A dated task is asked about the chosen number of days before, at 9am")
    func asksAheadOfTheDate() throws {
        let due = date(2026, 10, 31)
        let task = awaiting(due)
        let ask = try #require(task.nextScheduleAsk(now: date(2026, 9, 17, 12, 0)))

        let c = cal().dateComponents([.year, .month, .day, .hour, .minute], from: ask)
        #expect(c.year == 2026)
        #expect(c.month == 10)
        #expect(c.day == 24)
        #expect(c.hour == 9)
        #expect(c.minute == 0)
    }

    @Test("A different lead time moves the question, not the deadline")
    func leadTimeIsHonoured() throws {
        let due = date(2026, 11, 30)
        for (days, expected) in [(7, 23), (14, 16), (30, 31)] {
            let task = awaiting(due, days: days)
            let ask = try #require(task.nextScheduleAsk(now: date(2026, 9, 17, 12, 0)))
            let c = cal().dateComponents([.month, .day], from: ask)
            #expect(c.day == expected, "\(days) days before 30 Nov")
            #expect(c.month == (days == 30 ? 10 : 11))
        }
    }

    /// Adding the task inside its own lead time is the common case - the term is
    /// already underway. Asking "never" would be the wrong answer.
    @Test("A task added inside its own window is asked about anyway")
    func insideTheWindowStillAsks() throws {
        let due = date(2026, 9, 25)
        let task = awaiting(due)
        let now = date(2026, 9, 22, 12, 0)
        let ask = try #require(task.nextScheduleAsk(now: now))
        #expect(ask > now)
        #expect(ask < due)
        #expect(cal().dateComponents([.hour], from: ask).hour == 9)
    }

    @Test("Nothing is asked once the date has gone by")
    func pastDeadlineStopsAsking() {
        let task = awaiting(date(2026, 9, 25))
        #expect(task.nextScheduleAsk(now: date(2026, 10, 1, 12, 0)) == nil)
    }

    // MARK: The undated chase

    @Test("With no date at all the question repeats on its own cadence")
    func undatedRepeatsWeekly() throws {
        let task = awaiting(nil)
        let now = date(2026, 9, 17, 12, 0)
        let first = try #require(task.nextScheduleAsk(now: now))
        // Whole calendar days apart, not elapsed hours: 9am next Thursday is six
        // days and twenty-one hours after noon today, and still a week later.
        #expect(daysBetween(now, first) == 7)
        #expect(cal().dateComponents([.hour], from: first).hour == 9)

        task.scheduleAskedAt = first
        let second = try #require(task.nextScheduleAsk(now: first))
        #expect(daysBetween(first, second) == 7)
    }

    @Test("An undated task is chased on whatever cadence it was given")
    func undatedHonoursCadence() throws {
        let task = awaiting(nil, days: 14)
        let now = date(2026, 9, 17, 12, 0)
        let ask = try #require(task.nextScheduleAsk(now: now))
        #expect(daysBetween(now, ask) == 14)
    }

    // MARK: When it stops

    @Test("Setting a real time answers the question and ends it")
    func aTimeEndsTheQuestion() {
        let task = awaiting(date(2026, 10, 31))
        #expect(task.missingPiece == .time)
        task.isAllDay = false
        #expect(task.missingPiece == .nothing)
        #expect(task.nextScheduleAsk(now: date(2026, 9, 17, 12, 0)) == nil)
    }

    @Test("A date answers the question for something that had none")
    func aDateEndsTheQuestion() {
        let task = awaiting(nil)
        #expect(task.missingPiece == .date)
        task.dueDate = date(2027, 2, 12)
        task.isAllDay = false
        #expect(task.missingPiece == .nothing)
    }

    @Test("Turning the toggle off stops it, whatever is missing")
    func toggleOffStopsIt() {
        let task = awaiting(date(2026, 10, 31))
        task.awaitsSchedule = false
        #expect(task.missingPiece == .nothing)
        #expect(task.nextScheduleAsk(now: date(2026, 9, 17, 12, 0)) == nil)
    }

    @Test("A completed task is not chased")
    func completedIsNotChased() {
        let task = awaiting(date(2026, 10, 31))
        task.isCompleted = true
        #expect(task.nextScheduleAsk(now: date(2026, 9, 17, 12, 0)) == nil)
    }

    @Test("A task nobody asked to chase is never asked about")
    func untoggledIsSilent() {
        let task = TaskItem(title: "Progress Report 1", dueDate: date(2026, 10, 2))
        task.isAllDay = true
        #expect(task.missingPiece == .nothing)
        #expect(task.nextScheduleAsk(now: date(2026, 9, 17, 12, 0)) == nil)
    }

    // MARK: In the queue

    @Test("Questions join the notification window alongside reminders")
    func questionsEnterTheWindow() throws {
        let asking = awaiting(date(2026, 10, 31))
        asking.uid = "ask-me"
        let normal = TaskItem(title: "Progress Report 2", dueDate: date(2026, 10, 23))
        normal.uid = "normal"
        normal.timeZoneID = toronto.identifier
        normal.reminderMinutes = [1440, 60]

        let window = NotificationScheduler.window(
            from: [asking, normal], now: date(2026, 9, 17, 12, 0))

        let question = try #require(window.first { $0.identifier.hasSuffix("~ask") })
        #expect(question.kind == .question)
        #expect(question.isFinalCall == false)
        #expect(question.identifier == "ask-me~ask")
        #expect(window.contains { $0.kind == .reminder })
    }

    @Test("The question names what is actually missing")
    func questionWording() {
        let noTime = awaiting(date(2026, 10, 31))
        #expect(NotificationScheduler.question(for: noTime).contains("Saturday 31 October"))

        let noDate = awaiting(nil)
        #expect(NotificationScheduler.question(for: noDate).contains("no date"))
    }

    @Test("An undated task still reaches the window, which used to drop it")
    func undatedTasksAreNotFilteredOut() throws {
        let waiting = awaiting(nil)
        waiting.uid = "dhf-1"
        let window = NotificationScheduler.window(
            from: [waiting], now: date(2026, 9, 17, 12, 0))
        #expect(window.count == 1)
        #expect(window.first?.identifier == "dhf-1~ask")
    }

    @Test("Questions compete for the same budget rather than overflowing it")
    func questionsRespectTheBudget() {
        let tasks = (0..<40).map { i -> TaskItem in
            let t = awaiting(date(2026, 11, 1 + (i % 28)))
            t.uid = "t\(i)"
            t.reminderMinutes = [2880, 1440, 60]
            return t
        }
        let window = NotificationScheduler.window(
            from: tasks, now: date(2026, 9, 17, 12, 0), budget: 60)
        #expect(window.count == 60)
        #expect(window == window.sorted { $0.fireDate < $1.fireDate })
    }
}
