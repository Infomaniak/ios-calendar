/*
 Infomaniak Calendar - iOS App
 Copyright (C) 2026 Infomaniak Network SA

 This program is free software: you can redistribute it and/or modify
 it under the terms of the GNU General Public License as published by
 the Free Software Foundation, either version 3 of the License, or
 (at your option) any later version.

 This program is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.

 You should have received a copy of the GNU General Public License
 along with this program.  If not, see <http://www.gnu.org/licenses/>.
 */

@testable import CalendarCalendarView
@testable import CalendarCore
import CalendarCoreUI
import Foundation
import MultiplatformCalendar
import Testing

struct MoveEventUseCaseTests {
    @Test(arguments: [(3, 28, 1, 5400), (3, 28, 2, 1800), (10, 24, 1, 10800), (3, 28, 1, 93600)])
    func timedMovesPreserveDurationAndMatchPreview(month: Int, day: Int, hour: Int, duration: Int) throws {
        let calendar = try makeCalendar(timeZone: "Europe/Zurich")
        let start = try #require(calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: 30)))
        let end = start.addingTimeInterval(TimeInterval(duration))
        let target = try #require(calendar.date(byAdding: .day, value: 1, to: start))
        var draft = EventDraft(
            calendarId: "calendar-id",
            startDate: start,
            startTimeZone: calendar.timeZone,
            endDate: end,
            endTimeZone: calendar.timeZone
        )
        let original = try draft.toEventEditData()
        var preview = EventPlaceholder(creationWithColors: .preview, isAllDay: false, start: start, end: end)

        preview.move(to: target, calendar: calendar)
        draft.move(by: EventMoveOffset(days: 1), calendar: calendar)
        let saved = try original.replacingBounds(with: draft)

        #expect(draft.startDate == target)
        #expect(draft.endDate.timeIntervalSince(draft.startDate) == TimeInterval(duration))
        #expect(saved.timing.startInstantLocal().toNSDate() == preview.start)
        #expect(saved.timing.endInstantLocal().toNSDate() == preview.end)
    }

    @Test
    func replacingBoundsRejectsAnEndBeforeTheStart() throws {
        let start = Date(timeIntervalSince1970: 1000)
        var draft = EventDraft(calendarId: "calendar-id", startDate: start, endDate: start.addingTimeInterval(3600))
        let original = try draft.toEventEditData()
        draft.endDate = start.addingTimeInterval(-1800)

        #expect(throws: EventDraftValidator.ValidationError.invalidDates) {
            try original.replacingBounds(with: draft)
        }
    }

    @Test
    func replacingBoundsKeepsEveryOtherStoredField() throws {
        let startDate = Date(timeIntervalSince1970: 1000)
        var draft = EventDraft(
            calendarId: "calendar-id",
            title: "Event title",
            description: "Event description",
            startDate: startDate,
            endDate: startDate.addingTimeInterval(3600),
            alarms: [EventAlarmDraft(offset: .oneHourBefore)]
        )
        let organizer = Organizer(email: "organizer@example.com", displayName: "Organizer", contact: nil)
        let attendee = AttendeeEdit(email: "guest@example.com", displayName: "Guest", type: .individual, role: .requested)
        let original = try draft.toEventEditData()
        let stored = original.doCopy(
            title: original.title,
            timing: original.timing,
            location: LocationPlace(text: "Meeting room"),
            description: original.description_,
            timeBlocking: original.timeBlocking,
            classification: .private,
            calendarId: original.calendarId,
            eventColor: original.eventColor,
            alarms: original.alarms,
            attendees: [attendee],
            organizer: organizer,
            meetRoom: nil
        )

        draft.startDate = startDate.addingTimeInterval(86400)
        draft.endDate = startDate.addingTimeInterval(86400 + 3600)
        draft.alarms = []
        let moved = try stored.replacingBounds(with: draft)

        #expect(moved.timing.startInstantLocal().toNSDate() == draft.startDate)
        #expect(moved.timing.endInstantLocal().toNSDate() == draft.endDate)
        #expect(moved.classification == .private)
        let storedAlarms = try #require(stored.alarms as? AlarmListEditReplace)
        #expect(!storedAlarms.alarms.isEmpty)
        #expect(moved.alarms as? AlarmListEditReplace == storedAlarms)
        #expect(moved.attendees == stored.attendees)
        #expect(moved.organizer == stored.organizer)
        #expect(moved.timeBlocking == stored.timeBlocking)
        #expect(moved.title == stored.title)
        #expect(moved.description_ == stored.description_)
        #expect((moved.location as? LocationPlace)?.text == "Meeting room")
        #expect("\(moved.calendarId)" == "\(stored.calendarId)")
    }

    @Test
    func movingABiweeklyEventKeepsItsRecurrenceRule() throws {
        try expectMoveKeeps(rule: makeRule(freq: .weekly, interval: 2))
    }

    @Test
    func movingAnEventOnSeveralDaysOfTheMonthKeepsItsRecurrenceRule() throws {
        try expectMoveKeeps(rule: makeRule(freq: .monthly, byMonthDay: [1, 15]))
    }

    @Test
    func movingAnAllDayEventAcrossDaylightSavingTimeLandsOnTheDroppedDay() throws {
        let newYork = try makeCalendar(timeZone: "America/New_York")
        let paris = try makeCalendar(timeZone: "Europe/Paris")
        let start = try #require(paris.date(from: DateComponents(year: 2026, month: 3, day: 5)))
        var draft = try EventDraft(
            allDay: true,
            startDate: start,
            startTimeZone: paris.timeZone,
            endDate: #require(paris.date(byAdding: .day, value: 1, to: start)),
            endTimeZone: paris.timeZone
        )

        draft.move(by: EventMoveOffset(days: 5), calendar: newYork)

        let bounds = try #require(draft.sdkTiming().bounds as? EventBoundsAllDay)
        #expect(bounds.start == LocalDate(year: 2026, month: 3, day: 10))
        #expect(bounds.end == LocalDate(year: 2026, month: 3, day: 11))
    }

    @Test
    func droppingATimedEventOnTheAllDayBarLandsOnTheDroppedDay() throws {
        let tokyo = try makeCalendar(timeZone: "Asia/Tokyo")
        let paris = try makeCalendar(timeZone: "Europe/Paris")
        let start = try #require(paris.date(from: DateComponents(year: 2026, month: 3, day: 5, hour: 10)))
        var draft = EventDraft(
            startDate: start,
            startTimeZone: paris.timeZone,
            endDate: start.addingTimeInterval(3600),
            endTimeZone: paris.timeZone
        )
        let droppedDay = try #require(tokyo.date(from: DateComponents(year: 2026, month: 3, day: 10)))
        let schedule = try EventSchedule(
            isAllDay: true,
            startDate: droppedDay,
            endDate: #require(tokyo.date(byAdding: .day, value: 1, to: droppedDay))
        )

        draft.reschedule(schedule, calendar: tokyo)

        let bounds = try #require(draft.sdkTiming().bounds as? EventBoundsAllDay)
        #expect(bounds.start == LocalDate(year: 2026, month: 3, day: 10))
        #expect(bounds.end == LocalDate(year: 2026, month: 3, day: 11))
        #expect(draft.schedule(in: tokyo) == schedule)
    }

    private func makeCalendar(timeZone identifier: String) throws -> Foundation.Calendar {
        var calendar = Foundation.Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: identifier))
        return calendar
    }

    private func expectMoveKeeps(rule: RecurrenceRule) throws {
        var calendar = Foundation.Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let monday = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 18, hour: 10)))
        var draft = EventDraft(
            calendarId: "calendar-id",
            startDate: monday,
            endDate: monday.addingTimeInterval(3600),
            recurrence: .custom
        )
        draft.customRecurrence = CustomRecurrence(rule: rule, startDate: monday, calendar: draft.recurrenceCalendar)
        let rDate = IcalDateValueFloating(
            localDateTime: LocalDateTime(year: 2027, month: 1, day: 21, hour: 10, minute: 0, second: 0, nanosecond: 0)
        )
        let stored = try draft.toEventEditData()
        let original = stored.doCopy(
            title: stored.title,
            timing: stored.timing.doCopy(
                bounds: stored.timing.bounds,
                recurrenceRule: rule,
                rDates: [rDate],
                exDates: []
            ),
            location: stored.location,
            description: stored.description_,
            timeBlocking: stored.timeBlocking,
            classification: stored.classification,
            calendarId: stored.calendarId,
            eventColor: stored.eventColor,
            alarms: stored.alarms,
            attendees: stored.attendees,
            organizer: stored.organizer,
            meetRoom: stored.meetRoom
        )

        var duplicateDraft = draft
        duplicateDraft.calendarId = "destination-calendar"
        let organizer = Organizer(email: "new@example.com", displayName: "New organizer", contact: nil)
        duplicateDraft.organizer = organizer
        let duplicated = try duplicateDraft.toEventEditData(preserving: original)

        draft.move(by: EventMoveOffset(days: 1), calendar: calendar)
        let moved = try original.replacingBounds(with: draft)

        #expect(moved.timing.recurrenceRule == rule)
        #expect(moved.timing.rDates.first as? IcalDateValueFloating == rDate)
        #expect(moved.timing.startInstantLocal().toNSDate() == draft.startDate)

        #expect(duplicated.timing.recurrenceRule == rule)
        #expect(duplicated.timing.rDates.first as? IcalDateValueFloating == rDate)
        #expect("\(duplicated.calendarId)" == "destination-calendar")
        #expect(duplicated.organizer == organizer)
    }

    private func makeRule(freq: Frequency, interval: Int32 = 1, byMonthDay: [Int32] = []) -> RecurrenceRule {
        return RecurrenceRule(
            freq: freq,
            interval: interval,
            occurrenceCount: nil,
            until: nil,
            byDay: [],
            byMonthDay: byMonthDay.map { KotlinInt(int: $0) },
            byMonth: [],
            byOccurrencePosition: [],
            weekStart: nil,
            byHour: [],
            byMinute: [],
            bySecond: [],
            byYearDay: [],
            byWeekNumber: []
        )
    }
}
