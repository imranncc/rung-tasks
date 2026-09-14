import Testing
import Foundation
import SwiftData
@testable import RungCore

/// The importer writes real deadlines into a real store, so the tests it needs
/// are the ones that catch a wrong date rather than a crash: a reminder that
/// fires an hour late because of DST is indistinguishable from a bug you never
/// find until you miss something.
@Suite(.serialized)
struct TaskImportTests {

    // MARK: Fixtures

    @MainActor
    private func store() throws -> ModelContext {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: RungStore.schema, configurations: config)
        let context = ModelContext(container)
        context.insert(Board(name: "Inbox", sortIndex: 0, isInbox: true))
        context.insert(Board(name: "School", sortIndex: 1))
        for preset in LadderPreset.builtIns { context.insert(preset) }
        try context.save()
        return context
    }

    private func file(_ entries: [ImportEntry], zone: String = "America/Toronto") -> ImportFile {
        ImportFile(label: "test", defaultTimeZone: zone, defaultBoard: nil, tasks: entries)
    }

    private func tasks(_ context: ModelContext) -> [TaskItem] {
        (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
    }

    // MARK: Dates

    @Test("A wall-clock time means the same wall-clock time on both sides of DST")
    func dstHoldsWallClock() throws {
        let toronto = try #require(TimeZone(identifier: "America/Toronto"))
        // Toronto leaves DST at 02:00 on 1 November 2026: -04:00 before, -05:00 after.
        let before = try #require(TaskImporter.parseDue("2026-10-30 23:59", zone: toronto))
        let after  = try #require(TaskImporter.parseDue("2026-11-15 23:59", zone: toronto))

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = toronto
        for instant in [before.date, after.date] {
            let c = cal.dateComponents([.hour, .minute], from: instant)
            #expect(c.hour == 23)
            #expect(c.minute == 59)
        }
        // And they really are different offsets, or the test proves nothing.
        #expect(toronto.secondsFromGMT(for: before.date) != toronto.secondsFromGMT(for: after.date))
    }

    @Test("A date with no time is a whole day, filed at 23:59")
    func dateOnlyIsAllDay() throws {
        let toronto = try #require(TimeZone(identifier: "America/Toronto"))
        let parsed = try #require(TaskImporter.parseDue("2026-10-14", zone: toronto))
        #expect(parsed.allDay)
        var cal = Calendar(identifier: .gregorian); cal.timeZone = toronto
        #expect(cal.dateComponents([.hour, .minute], from: parsed.date).hour == 23)
    }

    @Test("Dates that do not exist are refused rather than rounded")
    func impossibleDatesRefused() throws {
        let toronto = try #require(TimeZone(identifier: "America/Toronto"))
        for bad in ["2026-02-31 09:00", "2026-13-01", "2026-10-14 25:00",
                    "2026-10-14 09:70", "14/10/2026", "next tuesday", "2026-10"] {
            #expect(TaskImporter.parseDue(bad, zone: toronto) == nil, "accepted \(bad)")
        }
    }

    @MainActor
    @Test("An unreadable date never becomes an undated task")
    func badDateDoesNotCreateUndated() throws {
        let context = try store()
        let report = TaskImporter.apply(
            file([ImportEntry(title: "FAB 4Z07 - Essay", due: "sometime in October")]),
            in: context, dryRun: false)
        #expect(report.rejected == 1)
        #expect(report.created == 0)
        #expect(tasks(context).isEmpty)
    }

    // MARK: Idempotence

    @MainActor
    @Test("Running the same file twice changes nothing the second time")
    func rerunIsANoOp() throws {
        let context = try store()
        let f = file([
            ImportEntry(title: "ORBIT 4Z07 - Lab 3", course: "ORBIT 4Z07",
                        due: "2026-10-14 22:00", ladder: "Assignment / Test"),
            ImportEntry(title: "FLORA 3Z09 - Reflection 1", course: "FLORA 3Z09",
                        due: "2026-10-20", ladder: "Reflection"),
        ])
        let first = TaskImporter.apply(f, in: context, dryRun: false)
        #expect(first.created == 2)
        #expect(tasks(context).count == 2)

        let second = TaskImporter.apply(f, in: context, dryRun: false)
        #expect(second.created == 0)
        #expect(second.unchanged == 2)
        #expect(tasks(context).count == 2)
    }

    @MainActor
    @Test("A corrected date updates the task rather than adding a second one")
    func correctionUpdatesInPlace() throws {
        let context = try store()
        let original = ImportEntry(title: "ROBOTICS 4Z09 - Assignment 1",
                                   due: "2026-10-14 22:00", ladder: "Assignment / Test")
        _ = TaskImporter.apply(file([original]), in: context, dryRun: false)

        var moved = original
        moved.due = "2026-10-16 22:00"
        let report = TaskImporter.apply(file([moved]), in: context, dryRun: false)

        #expect(report.updated == 1)
        #expect(report.created == 0)
        let all = tasks(context)
        #expect(all.count == 1)

        let toronto = try #require(TimeZone(identifier: "America/Toronto"))
        var cal = Calendar(identifier: .gregorian); cal.timeZone = toronto
        let day = cal.dateComponents([.day], from: try #require(all.first?.dueDate)).day
        #expect(day == 16)
    }

    @MainActor
    @Test("Titles match the way a person reads them")
    func titleMatchingIsForgiving() throws {
        let context = try store()
        _ = TaskImporter.apply(file([ImportEntry(title: "FAB 4Z07 - Ethics case study",
                                                 due: "2026-10-14")]), in: context, dryRun: false)
        let report = TaskImporter.apply(
            file([ImportEntry(title: "  fab 4Z07 -  Ethics   case study ", due: "2026-10-14")]),
            in: context, dryRun: false)
        #expect(report.created == 0)
        #expect(tasks(context).count == 1)
    }

    // MARK: Dry run

    @MainActor
    @Test("A dry run writes nothing at all")
    func dryRunIsInert() throws {
        let context = try store()
        let report = TaskImporter.apply(
            file([ImportEntry(title: "ORBIT 4Z08 - Final report", course: "ORBIT 4Z08",
                              due: "2026-12-05", ladder: "Long lead")]),
            in: context, dryRun: true)
        #expect(report.created == 1)
        #expect(report.dryRun)
        #expect(tasks(context).isEmpty)
        #expect(((try? context.fetch(FetchDescriptor<RungCore.Tag>())) ?? []).isEmpty)
    }

    // MARK: Ladders and tags

    @MainActor
    @Test("A named ladder becomes that ladder's reminders")
    func ladderResolves() throws {
        let context = try store()
        _ = TaskImporter.apply(file([ImportEntry(title: "Quiz 4", due: "2026-11-02 22:00",
                                                 ladder: "Quiz")]), in: context, dryRun: false)
        let task = try #require(tasks(context).first)
        #expect(task.reminderMinutes == [720, 480, 180, 60])
        #expect(task.ladderID == "Quiz")
    }

    @MainActor
    @Test("Explicit offsets beat the named ladder")
    func explicitRemindersWin() throws {
        let context = try store()
        _ = TaskImporter.apply(file([ImportEntry(title: "Midterm", due: "2026-11-02 13:30",
                                                 ladder: "Quiz", reminders: [10080, 1440, 60])]),
                               in: context, dryRun: false)
        let task = try #require(tasks(context).first)
        #expect(task.reminderMinutes == [10080, 1440, 60])
    }

    @MainActor
    @Test("A ladder that does not exist is reported, not guessed at")
    func unknownLadderIsReported() throws {
        let context = try store()
        let report = TaskImporter.apply(
            file([ImportEntry(title: "Group presentation", due: "2026-11-10 11:00",
                              ladder: "Viva Voce")]), in: context, dryRun: false)
        #expect(report.created == 1)
        #expect(report.problems.contains { $0.contains("Viva Voce") })
        #expect(try #require(tasks(context).first).reminderMinutes.isEmpty)
    }

    @MainActor
    @Test("Reminders without a deadline are dropped, because they cannot fire")
    func remindersNeedADeadline() throws {
        let context = try store()
        let report = TaskImporter.apply(
            file([ImportEntry(title: "Draft the personal statement", ladder: "Long lead")]),
            in: context, dryRun: false)
        #expect(report.created == 1)
        #expect(report.problems.contains { $0.contains("need a due date") })
        let task = try #require(tasks(context).first)
        #expect(task.dueDate == nil)
        #expect(task.reminderMinutes.isEmpty)
    }

    @MainActor
    @Test("A course becomes a tag once, reused by every task that names it")
    func courseTagIsSharedNotDuplicated() throws {
        let context = try store()
        _ = TaskImporter.apply(file([
            ImportEntry(title: "A1", course: "ROBOTICS 4Z09", due: "2026-10-14"),
            ImportEntry(title: "A2", course: "ROBOTICS 4Z09", due: "2026-11-14"),
            ImportEntry(title: "R1", course: "FLORA 3Z09", due: "2026-10-20"),
        ]), in: context, dryRun: false)
        let tags = (try? context.fetch(FetchDescriptor<RungCore.Tag>())) ?? []
        #expect(tags.count == 2)
        #expect(Set(tags.map(\.colorHex)).count == 2)
        #expect(tasks(context).allSatisfy { ($0.tags ?? []).count == 1 })
    }

    @MainActor
    @Test("A task with a course lands in School; one without lands in Inbox")
    func boardDefaults() throws {
        let context = try store()
        _ = TaskImporter.apply(file([
            ImportEntry(title: "Lab report", course: "ORBIT 4Z07", due: "2026-10-14"),
            ImportEntry(title: "Renew the health plan", due: "2026-10-18"),
        ]), in: context, dryRun: false)
        let byTitle = Dictionary(uniqueKeysWithValues: tasks(context).map { ($0.title, $0) })
        #expect(byTitle["Lab report"]?.board?.name == "School")
        #expect(byTitle["Renew the health plan"]?.board?.isInbox == true)
    }

    // MARK: File-level problems

    @MainActor
    @Test("The same title twice in one file is reported and applied once")
    func duplicateTitlesInFile() throws {
        let context = try store()
        let report = TaskImporter.apply(file([
            ImportEntry(title: "Reflection 2", due: "2026-10-20"),
            ImportEntry(title: "reflection 2", due: "2026-11-20"),
        ]), in: context, dryRun: false)
        #expect(tasks(context).count == 1)
        #expect(report.problems.contains { $0.localizedCaseInsensitiveContains("twice") })
    }

    @MainActor
    @Test("A blank title is skipped rather than creating an untitled row")
    func blankTitleSkipped() throws {
        let context = try store()
        let report = TaskImporter.apply(file([ImportEntry(title: "   ", due: "2026-10-20")]),
                                        in: context, dryRun: false)
        #expect(tasks(context).isEmpty)
        #expect(report.problems.contains { $0.contains("blank title") })
    }

    @MainActor
    @Test("An unusable file time zone stops the whole import")
    func badFileTimeZoneStopsEverything() throws {
        let context = try store()
        let report = TaskImporter.apply(
            file([ImportEntry(title: "A1", due: "2026-10-14")], zone: "Mars/Olympus"),
            in: context, dryRun: false)
        #expect(tasks(context).isEmpty)
        #expect(report.problems.contains { $0.contains("Mars/Olympus") })
    }

    @MainActor
    @Test("A per-task time zone overrides the file's")
    func perTaskTimeZone() throws {
        let context = try store()
        _ = TaskImporter.apply(file([
            ImportEntry(title: "Submit while away", due: "2026-10-14 09:00",
                        timeZone: "Europe/Madrid"),
        ]), in: context, dryRun: false)
        let task = try #require(tasks(context).first)
        #expect(task.timeZoneID == "Europe/Madrid")
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = try #require(TimeZone(identifier: "Europe/Madrid"))
        #expect(cal.dateComponents([.hour], from: try #require(task.dueDate)).hour == 9)
    }

    // MARK: Decoding

    @Test("The file format survives a round trip through JSON")
    func decodesFromJSON() throws {
        let json = """
        {
          "label": "Fall 2026",
          "defaultTimeZone": "America/Toronto",
          "tasks": [
            { "title": "A1", "course": "ROBOTICS 4Z09", "due": "2026-10-14 22:00",
              "ladder": "Assignment / Test", "priority": 3 },
            { "title": "Read the outline", "notes": "before the first tutorial" }
          ]
        }
        """
        let file = try JSONDecoder().decode(ImportFile.self, from: try #require(json.data(using: .utf8)))
        #expect(file.tasks.count == 2)
        #expect(file.tasks[0].ladder == "Assignment / Test")
        #expect(file.tasks[0].priority == 3)
        #expect(file.tasks[1].due == nil)
    }

    @MainActor
    @Test("Reminders that would already have fired are still stored; the scheduler decides")
    func pastRemindersAreStoredNotDropped() throws {
        let context = try store()
        _ = TaskImporter.apply(file([ImportEntry(title: "Already gone", due: "2020-01-01 09:00",
                                                 ladder: "Quiz")]), in: context, dryRun: false)
        let task = try #require(tasks(context).first)
        #expect(task.reminderMinutes == [720, 480, 180, 60])
        #expect(task.pendingFireDates().isEmpty)
    }

    // MARK: Groups

    // `Tag` alone is ambiguous here: Swift Testing has one too.
    private func groups(_ context: ModelContext) -> [RungCore.Tag] {
        (try? context.fetch(FetchDescriptor<RungCore.Tag>())) ?? []
    }

    @MainActor
    @Test("A group with no tasks is still created, with the colour it was given")
    func groupWithoutTasksIsCreated() throws {
        let context = try store()
        let file = ImportFile(label: "colours", defaultTimeZone: "America/Toronto",
                              defaultBoard: nil,
                              groups: [ImportGroup(name: "FLORA 2Z09", color: "#E5C62F")],
                              tasks: [])
        let report = TaskImporter.apply(file, in: context, dryRun: false)

        let tag = try #require(groups(context).first { $0.name == "FLORA 2Z09" })
        #expect(tag.colorHex == "#E5C62F")
        #expect(report.groups.first?.action == "created")
        // A course with nothing announced yet must not invent a task for itself.
        #expect(tasks(context).isEmpty)
    }

    @MainActor
    @Test("Re-running recolours an existing group rather than making a second one")
    func groupIsRecolouredNotDuplicated() throws {
        let context = try store()
        _ = TaskImporter.apply(file([ImportEntry(title: "A", course: "FLORA 3QQ9")]),
                               in: context, dryRun: false)
        let first = try #require(groups(context).first { $0.name == "FLORA 3QQ9" })
        let handedOut = first.colorHex

        let recolour = ImportFile(label: "colours", defaultTimeZone: "America/Toronto",
                                  defaultBoard: nil,
                                  groups: [ImportGroup(name: "FLORA 3QQ9", color: "#2C6FD1")],
                                  tasks: [])
        let report = TaskImporter.apply(recolour, in: context, dryRun: false)

        #expect(groups(context).filter { $0.name.lowercased() == "flora 3qq9" }.count == 1)
        #expect(first.colorHex == "#2C6FD1")
        #expect(first.colorHex != handedOut || handedOut == "#2C6FD1")
        #expect(report.groups.first?.action == "recoloured")
    }

    @MainActor
    @Test("A colour that is not #RRGGBB is refused, and the group keeps the one it had")
    func badColourIsRefused() throws {
        let context = try store()
        let made = ImportFile(label: "colours", defaultTimeZone: "America/Toronto",
                              defaultBoard: nil,
                              groups: [ImportGroup(name: "ROBOTICS 4Z09", color: "#1B7355")],
                              tasks: [])
        _ = TaskImporter.apply(made, in: context, dryRun: false)

        let bad = ImportFile(label: "colours", defaultTimeZone: "America/Toronto",
                             defaultBoard: nil,
                             groups: [ImportGroup(name: "ROBOTICS 4Z09", color: "dark green")],
                             tasks: [])
        let report = TaskImporter.apply(bad, in: context, dryRun: false)

        let tag = try #require(groups(context).first { $0.name == "ROBOTICS 4Z09" })
        #expect(tag.colorHex == "#1B7355")
        #expect(report.problems.count == 1)
    }

    @MainActor
    @Test("A dry run reports the colour it would set without writing it")
    func groupDryRunWritesNothing() throws {
        let context = try store()
        let file = ImportFile(label: "colours", defaultTimeZone: "America/Toronto",
                              defaultBoard: nil,
                              groups: [ImportGroup(name: "FLORA 2Z09", color: "#E5C62F")],
                              tasks: [])
        let report = TaskImporter.apply(file, in: context, dryRun: true)

        #expect(report.groups.first?.action == "created")
        #expect(groups(context).isEmpty)
    }
    // MARK: Repeats

    @MainActor
    @Test("A weekly lecture is one repeating row, not twelve")
    func repeatIsImported() throws {
        let context = try store()
        let report = TaskImporter.apply(file([
            ImportEntry(title: "ROBOTICS 4QQ9 - Lecture", due: "2026-09-22 09:30",
                        ladder: "Quiz", repeatRule: "weekly")
        ]), in: context, dryRun: false)

        let task = try #require(tasks(context).first)
        #expect(task.repeatRule == .weekly)
        #expect(report.rows.first?.detail == "every week")

        // And it rolls forward rather than closing, which is the whole point.
        #expect(task.completeOrRecur() == true)
        #expect(task.isCompleted == false)
    }

    @MainActor
    @Test("The labels a person would actually type are accepted")
    func repeatParsesFriendlyForms() {
        #expect(RepeatRule.parse("weekly") == .weekly)
        #expect(RepeatRule.parse("Every week") == .weekly)
        #expect(RepeatRule.parse("weekdays") == .weekdays)
        #expect(RepeatRule.parse("every other week") == .biweekly)
        #expect(RepeatRule.parse("every 3 days") == .every(3, .day))
        #expect(RepeatRule.parse("every 2 weeks") == .biweekly)
        // The stored form round-trips, so a report can be fed back in.
        #expect(RepeatRule.parse("every:6:month") == .every(6, .month))
        #expect(RepeatRule.parse("none") == .never)
    }

    @MainActor
    @Test("A repeat it cannot read is refused, not quietly filed as a one-off")
    func unreadableRepeatIsRejected() throws {
        let context = try store()
        let report = TaskImporter.apply(file([
            ImportEntry(title: "Lecture", due: "2026-09-22 09:30", repeatRule: "every fortnight-ish")
        ]), in: context, dryRun: false)

        #expect(tasks(context).isEmpty)
        #expect(report.rejected == 1)
    }

    @MainActor
    @Test("Changing only the repeat still reports the row as updated")
    func repeatCountsAsAChange() throws {
        let context = try store()
        let once = ImportEntry(title: "Lab", due: "2026-09-22 09:30")
        _ = TaskImporter.apply(file([once]), in: context, dryRun: false)

        let weekly = ImportEntry(title: "Lab", due: "2026-09-22 09:30", repeatRule: "weekly")
        // Dry run first: it has its own change detection, and it used to miss
        // fields that the real run wrote.
        let dry = TaskImporter.apply(file([weekly]), in: context, dryRun: true)
        #expect(dry.updated == 1)

        let real = TaskImporter.apply(file([weekly]), in: context, dryRun: false)
        #expect(real.updated == 1)
        #expect(tasks(context).first?.repeatRule == .weekly)
    }

    @MainActor
    @Test("The repeat survives a round trip through JSON under the key 'repeat'")
    func repeatDecodesFromTheObviousKey() throws {
        let json = """
        { "tasks": [ { "title": "Lecture", "due": "2026-09-22 09:30", "repeat": "weekly" } ] }
        """
        let file = try JSONDecoder().decode(ImportFile.self, from: try #require(json.data(using: .utf8)))
        #expect(file.tasks[0].repeatRule == "weekly")
    }

}
