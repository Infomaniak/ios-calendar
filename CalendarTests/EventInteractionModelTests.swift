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
@testable import CalendarCoreUI
import Foundation
import MultiplatformCalendar
import Testing

@MainActor
struct EventInteractionModelTests {
    private let calendar = Foundation.Calendar.current

    @Test
    func draggingASliceMovesTheWholeOccurrenceWhereThePreviewShowsIt() throws {
        // Friday 22:00 to Saturday 03:00, dragged by its Saturday slice (00:00 to 03:00).
        let event = makeSliceSummary()
        let monday = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 18)))
        let proposedStart = try #require(calendar.date(bySettingHour: 10, minute: 0, second: 0, of: monday))
        let model = EventInteractionModel()
        _ = EventDragTracker.begin(event)
        defer { EventDragTracker.end() }

        #expect(model.hover(day: monday, proposedStart: proposedStart, area: .timeline, calendar: calendar))

        let placeholder = try #require(model.placeholder)
        #expect(placeholder.start == calendar.date(bySettingHour: 8, minute: 0, second: 0, of: monday))
        #expect(placeholder.end == calendar.date(bySettingHour: 13, minute: 0, second: 0, of: monday))
    }

    @Test
    func anAllDayPlaceholderKeepsItsNumberOfDaysAcrossDaylightSavingTime() throws {
        var zurich = Foundation.Calendar(identifier: .gregorian)
        zurich.timeZone = try #require(TimeZone(identifier: "Europe/Zurich"))
        // Daylight saving time starts on Sunday 29 March 2026, which lasts 23 hours.
        let sunday = try #require(zurich.date(from: DateComponents(year: 2026, month: 3, day: 29)))
        let monday = try #require(zurich.date(byAdding: .day, value: 1, to: sunday))
        let tuesday = try #require(zurich.date(byAdding: .day, value: 2, to: sunday))
        var placeholder = EventPlaceholder(creationWithColors: .preview, isAllDay: true, start: sunday, end: monday)

        placeholder.move(to: monday, calendar: zurich)

        #expect(placeholder.start == monday)
        #expect(placeholder.end == tuesday)
    }

    private func makeSliceSummary() -> UIEventSummary {
        let themedColor = ThemedColor(light: 0, dark: 0)
        let colors = EventColors(
            calendarSourceColor: 0,
            sourceColor: 0,
            containerColor: 0,
            onContainerColor: themedColor,
            containerVariantColor: 0,
            onContainerVariantColor: themedColor
        )
        let start = LocalDateTime(year: 2027, month: 1, day: 15, hour: 22, minute: 0, second: 0, nanosecond: 0)
        let end = LocalDateTime(year: 2027, month: 1, day: 16, hour: 3, minute: 0, second: 0, nanosecond: 0)
        let sliceStart = LocalDateTime(year: 2027, month: 1, day: 16, hour: 0, minute: 0, second: 0, nanosecond: 0)
        let summary = EventSummary(
            occurrenceId: OccurrenceId.Master(masterId: "event"),
            calendarId: "calendar",
            title: "Party",
            location: nil,
            status: .confirmed,
            colors: colors,
            timing: EventTiming(
                bounds: EventBoundsFloating(start: start, end: end),
                recurrenceRule: nil,
                rDates: [],
                exDates: []
            ),
            hasAttendees: false,
            hasMeetRoom: false,
            hasPlace: false,
            isBookable: false,
            isRecurring: false,
            myStatus: nil,
            canEdit: true
        )
        return UIEventSummary(eventDaySlice: EventDaySlice(
            event: summary,
            date: sliceStart.date,
            displayStart: sliceStart,
            displayEnd: end,
            position: DaySpanPosition(index: 1, count: 2)
        ))
    }
}
