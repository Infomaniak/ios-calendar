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

import CalendarCoreUI
import CalendarResources
import Foundation
import MultiplatformCalendar

struct EventPlaceholder: Equatable, EventCellStylable {
    enum Kind: Equatable {
        case creation
        case move
    }

    let kind: Kind

    let title: String
    let location: String?
    let hasAttendees: Bool
    let hasMeetRoom: Bool
    let hasBookableRoom: Bool
    let colors: UIEventColor
    let status: EventStatus?
    let myStatus: UIParticipationStatus?
    let isAllDay: Bool
    var start: Date
    var end: Date

    init(creationWithColors colors: UIEventColor, isAllDay: Bool, start: Date, end: Date) {
        kind = .creation
        title = CalendarResourcesStrings.newEventTitle
        location = nil
        hasAttendees = false
        hasMeetRoom = false
        hasBookableRoom = false
        self.colors = colors
        self.isAllDay = isAllDay
        self.start = start
        self.end = end
        status = nil
        myStatus = nil
    }

    init(moving event: UIEventSummary, to start: Date, calendar: Foundation.Calendar) {
        self.init(
            moving: event,
            isAllDay: event.isAllDay,
            start: start,
            end: Self.end(
                movingFrom: event.startDate,
                to: start,
                endingAt: event.endDate,
                isAllDay: event.isAllDay,
                calendar: calendar
            )
        )
    }

    init(moving event: UIEventSummary, isAllDay: Bool, start: Date, end: Date) {
        kind = .move
        title = event.title
        location = event.location
        hasAttendees = event.hasAttendees
        hasMeetRoom = event.hasMeetRoom
        hasBookableRoom = event.hasBookableRoom
        colors = event.colors
        status = event.status
        myStatus = event.myStatus
        self.isAllDay = isAllDay
        self.start = start
        self.end = end
    }

    /// Whether the placeholder is displayed on `day`. The end is exclusive, as for all-day events.
    func overlaps(day: Date, calendar: Foundation.Calendar) -> Bool {
        guard let day = calendar.dateInterval(of: .day, for: day) else { return false }
        return start < day.end && (end > day.start || start >= day.start)
    }

    mutating func move(to newStart: Date, calendar: Foundation.Calendar) {
        end = Self.end(movingFrom: start, to: newStart, endingAt: end, isAllDay: isAllDay, calendar: calendar)
        start = newStart
    }

    private static func end(
        movingFrom start: Date,
        to newStart: Date,
        endingAt end: Date,
        isAllDay: Bool,
        calendar: Foundation.Calendar
    ) -> Date {
        let elapsed = newStart.addingTimeInterval(end.timeIntervalSince(start))
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end)).day
        guard isAllDay, let days, let allDayEnd = calendar.date(byAdding: .day, value: days, to: newStart) else {
            return elapsed
        }

        return allDayEnd
    }
}
