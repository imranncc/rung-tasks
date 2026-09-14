import Testing
import Foundation
import SwiftData
@testable import RungCore

/// What a notification actually says.
///
/// The old wording was "Due in 2 days - Sun 20 Sep, 11:59 PM" under a title of
/// "ASTROLAB 5Z09 - Submit...", which is the same fact told twice above a line
/// that got cut before it said which task it was about. Two deadlines on the
/// same day arrived looking identical. These pin the replacement down.
@Suite(.serialized)
struct NotificationTextTests {
    private let toronto = TimeZone(identifier: "America/Toronto")!

    private func cal() -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = toronto
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 23, _ min: Int = 59) -> Date {
        cal().date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    private func body(_ due: Date, allDay: Bool, now: Date) -> String {
        NotificationScheduler.body(due: due, allDay: allDay, timeZone: toronto, now: now)
    }

    private func short(_ due: Date, allDay: Bool, now: Date) -> String {
        NotificationScheduler.shortWhen(due: due, allDay: allDay, timeZone: toronto, now: now)
    }

    // MARK: The widget's narrower version of the same line

    @Test("The widget keeps the near words and drops the far weekday")
    func shortWhenNamesNearDaysAndNumbersFarOnes() {
        let now = date(2026, 9, 19, 8, 25)
        #expect(short(date(2026, 9, 19), allDay: true, now: now) == "Today")
        #expect(short(date(2026, 9, 20), allDay: true, now: now) == "Tomorrow")
        #expect(short(date(2026, 9, 18), allDay: true, now: now) == "Yesterday")

        // A row 340pt wide cannot spend "Fri, Sep 25, 11:59 PM" on a date, so
        // the weekday goes. The month and day are what is being read.
        let far = short(date(2026, 9, 25), allDay: true, now: now)
        #expect(!far.contains("Fri"))
        #expect(far.contains("25"))
    }

    @Test("The widget shows a clock only where it changes today's plan")
    func shortWhenCarriesTimeOnlyForTodayAndTomorrow() {
        let now = date(2026, 9, 19, 8, 25)
        #expect(short(date(2026, 9, 19, 15, 0), allDay: false, now: now).hasPrefix("Today "))
        #expect(short(date(2026, 9, 20, 15, 0), allDay: false, now: now).hasPrefix("Tomorrow "))

        // Next Friday at 11:59 PM is a Friday deadline. The minutes are noise
        // in a widget row and cost the title the width it needed.
        let far = short(date(2026, 9, 25, 23, 59), allDay: false, now: now)
        #expect(!far.contains("59"))
        #expect(!far.contains(":"))
    }

    @Test("The widget's wording still agrees with the notification's")
    func shortWhenAgreesWithBodyOnTheNamedDays() {
        let now = date(2026, 9, 19, 8, 25)
        for offset in [-1, 0, 1] {
            let due = date(2026, 9, 19 + offset)
            #expect(short(due, allDay: true, now: now) == body(due, allDay: true, now: now))
        }
    }

    // MARK: The date line

    @Test("A whole day is named, not dated")
    func allDayReadsAsTheDayItself() {
        let now = date(2026, 9, 19, 8, 25)
        #expect(body(date(2026, 9, 20), allDay: true, now: now) == "Tomorrow")
        #expect(body(date(2026, 9, 19), allDay: true, now: now) == "Today")
        #expect(body(date(2026, 9, 18), allDay: true, now: now) == "Yesterday")
    }

    @Test("A time is added only when the task has one")
    func timedTasksCarryTheirTime() {
        let now = date(2026, 9, 19, 8, 25)
        let timed = body(date(2026, 9, 20, 15, 0), allDay: false, now: now)
        #expect(timed.hasPrefix("Tomorrow, "))
        #expect(timed != "Tomorrow")
        // Locale decides 3:00 PM vs 15:00, so the digit is the safe assertion.
        #expect(timed.contains("3") || timed.contains("15"))
    }

    @Test("Further out than yesterday-to-tomorrow, the day is spelled")
    func distantDatesAreSpelled() {
        let now = date(2026, 9, 19, 8, 25)
        let far = body(date(2026, 12, 16), allDay: true, now: now)
        #expect(!far.contains("Today"))
        #expect(!far.contains("Tomorrow"))
        #expect(far.contains("Dec"))
        // Same year, so the year is noise.
        #expect(!far.contains("2026"))
    }

    @Test("A date in another year says which")
    func otherYearsAreDisambiguated() {
        let now = date(2026, 9, 19, 8, 25)
        #expect(body(date(2027, 1, 12), allDay: true, now: now).contains("2027"))
    }

    @Test("The wording he objected to is gone")
    func noRestatementOfTheLeadTime() {
        let now = date(2026, 9, 19, 8, 25)
        for allDay in [true, false] {
            for due in [date(2026, 9, 19, 9, 0), date(2026, 9, 20), date(2026, 12, 16)] {
                let line = body(due, allDay: allDay, now: now)
                #expect(!line.contains("Due"))
                #expect(!line.contains("\u{2014}"))   // em dash
                #expect(!line.contains(" in "))
            }
        }
    }

    @Test("A reminder describes the deadline from where it will be read")
    func wordingFollowsTheFireDate() {
        // Two rungs of one ladder on a task due Sunday at 11:59 PM: one fires
        // Saturday night, one fires an hour before. Built on Saturday, both
        // would say "Tomorrow" if the wording were fixed at scheduling time -
        // and the second would be a lie by the time anyone read it.
        let due = date(2026, 9, 20, 23, 59)
        let nightBefore = date(2026, 9, 19, 23, 59)
        let hourBefore  = date(2026, 9, 20, 22, 59)

        #expect(body(due, allDay: false, now: nightBefore).hasPrefix("Tomorrow"))
        #expect(body(due, allDay: false, now: hourBefore).hasPrefix("Today"))
    }

    @Test("The window builds each rung against its own fire date")
    func windowWordsEachRungSeparately() throws {
        let container = try ModelContainer(
            for: TaskItem.self, Board.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)

        let task = TaskItem(title: "Submit Team Charter", dueDate: date(2026, 9, 20, 23, 59))
        task.timeZoneID = toronto.identifier
        task.isAllDay = false
        task.reminderMinutes = [1440, 60]
        context.insert(task)

        let items = NotificationScheduler.window(from: [task], now: date(2026, 9, 19, 8, 0))
        #expect(items.count == 2)

        let dayBefore = try #require(items.first { $0.identifier.hasSuffix("1440") })
        let lastCall  = try #require(items.first { $0.identifier.hasSuffix("60") })
        #expect(dayBefore.body.hasPrefix("Tomorrow"))
        #expect(lastCall.body.hasPrefix("Today"))
    }

    // MARK: The title

    @Test("The title keeps the course code it was filed under")
    func courseCodeSurvivesIntoTheNotification() throws {
        let container = try ModelContainer(
            for: TaskItem.self, Board.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)

        let course = Tag(name: "GARDEN 2QQ9", colorHex: "FF6B6B")
        context.insert(course)
        let task = TaskItem(title: "GARDEN 2QQ9 - Quiz 1")
        task.tags = [course]
        context.insert(task)

        // This used to strip the prefix. It was the wrong read of "I hate the
        // em dash": the objection was the character, not the course, and the
        // course is how two deadlines on one day are told apart at a glance.
        #expect(NotificationScheduler.displayTitle(for: task) == "GARDEN 2QQ9 - Quiz 1")
    }

    @Test("Every kind of long dash comes out as the one on the keyboard")
    func dashesAreNormalised() throws {
        let container = try ModelContainer(
            for: TaskItem.self, Board.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)

        let em = TaskItem(title: "ASTROLAB 5Z09 \u{2014} Submit Team Charter")
        let en = TaskItem(title: "ASTROLAB 5Z09 \u{2013} Submit Team Charter")
        let minus = TaskItem(title: "ASTROLAB 5Z09 \u{2212} Submit Team Charter")
        for t in [em, en, minus] { context.insert(t) }

        for task in [em, en, minus] {
            let out = NotificationScheduler.displayTitle(for: task)
            #expect(out == "ASTROLAB 5Z09 - Submit Team Charter")
            #expect(!out.contains("\u{2014}"))
            #expect(!out.contains("\u{2013}"))
        }
    }

    @Test("The course splits off the work for places too narrow for both")
    func titleSplitsIntoCourseAndWork() throws {
        let container = try ModelContainer(
            for: TaskItem.self, Board.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let course = Tag(name: "ASTROLAB 5Z09", colorHex: "FF6B6B")
        context.insert(course)
        let task = TaskItem(title: "ASTROLAB 5Z09 - Mind Map")
        task.tags = [course]
        context.insert(task)

        // The small widget is 158pt wide. Whole, this row read "ASTROLAB 5P..."
        // and said nothing about what was due.
        let parts = NotificationScheduler.split(for: task)
        #expect(parts.course == "ASTROLAB 5Z09")
        #expect(parts.work == "Mind Map")
        // The full title is untouched for everywhere that fits it.
        #expect(NotificationScheduler.displayTitle(for: task) == "ASTROLAB 5Z09 - Mind Map")
    }

    @Test("A dash that is not a course boundary does not split")
    func unrelatedDashDoesNotSplit() throws {
        let container = try ModelContainer(
            for: TaskItem.self, Board.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let course = Tag(name: "GARDEN 2QQ9", colorHex: "FF6B6B")
        context.insert(course)
        let task = TaskItem(title: "Read chapters 8 - 9 before the tutorial")
        task.tags = [course]
        context.insert(task)

        let parts = NotificationScheduler.split(for: task)
        #expect(parts.course == nil)
        #expect(parts.work == "Read chapters 8 - 9 before the tutorial")
    }

    @Test("A title that is only its course keeps the course")
    func titleOfNothingButCourseSurvives() throws {
        let container = try ModelContainer(
            for: TaskItem.self, Board.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let course = Tag(name: "ASTROLAB 5Z09", colorHex: "FF6B6B")
        context.insert(course)
        let task = TaskItem(title: "ASTROLAB 5Z09 - ")
        task.tags = [course]
        context.insert(task)

        // An empty row says less than a redundant one.
        let parts = NotificationScheduler.split(for: task)
        #expect(!parts.work.isEmpty)
    }

    @Test("A title with no dash at all is passed through untouched")
    func plainTitlesAreLeftAlone() throws {
        let container = try ModelContainer(
            for: TaskItem.self, Board.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let task = TaskItem(title: "Read chapters 8 - 9 before the tutorial")
        context.insert(task)

        #expect(NotificationScheduler.displayTitle(for: task)
                == "Read chapters 8 - 9 before the tutorial")
    }
}
