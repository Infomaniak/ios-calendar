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

@testable import CalendarCore
import Foundation
import MultiplatformCalendar
import Testing

struct MoveEventUseCaseTests {
    @Test
    func replacingTimingKeepsEveryOtherStoredField() throws {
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
        let moved = try stored.replacingTiming(with: draft)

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
}
