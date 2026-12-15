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

import Foundation
import InfomaniakDI
import MultiplatformCalendar

public struct EventMoveOffset: Equatable, Hashable, Sendable {
    public let days: Int
    public let seconds: TimeInterval

    public var isZero: Bool {
        return days == 0 && seconds == 0
    }

    public init(days: Int = 0, seconds: TimeInterval = 0) {
        self.days = days
        self.seconds = seconds
    }

    public init(from start: Date, to newStart: Date, calendar: Foundation.Calendar) {
        let days = calendar.numberOfDays(from: start, to: newStart)
        let shiftedStart = calendar.date(byAdding: .day, value: days, to: start) ?? start

        self.init(days: days, seconds: newStart.timeIntervalSince(shiftedStart))
    }

    public func apply(to date: Date, calendar: Foundation.Calendar) -> Date {
        let shiftedDay = calendar.date(byAdding: .day, value: days, to: date) ?? date
        return shiftedDay.addingTimeInterval(seconds)
    }
}

public struct EventSchedule: Equatable, Hashable, Sendable {
    public let isAllDay: Bool
    public let startDate: Date
    public let endDate: Date

    public init(isAllDay: Bool, startDate: Date, endDate: Date) {
        self.isAllDay = isAllDay
        self.startDate = startDate
        self.endDate = endDate
    }

    public func moved(to start: Date, calendar: Foundation.Calendar) -> EventSchedule {
        let end: Date
        if isAllDay {
            let days = calendar.numberOfDays(from: startDate, to: endDate)
            end = calendar.date(byAdding: .day, value: days, to: start) ?? start
        } else {
            end = start.addingTimeInterval(endDate.timeIntervalSince(startDate))
        }
        return EventSchedule(isAllDay: isAllDay, startDate: start, endDate: end)
    }
}

public struct EventMoveResult: Equatable, Sendable {
    public let previousSchedule: EventSchedule
    public let newSchedule: EventSchedule

    public init(previousSchedule: EventSchedule, newSchedule: EventSchedule) {
        self.previousSchedule = previousSchedule
        self.newSchedule = newSchedule
    }
}

public enum EventMoveChange: Hashable, Sendable {
    case offset(EventMoveOffset)
    case schedule(EventSchedule)
}

public struct MoveEventUseCase: Sendable {
    public init() {}

    @discardableResult
    public func execute(
        occurrenceId: String,
        change: EventMoveChange,
        scope: RecurrenceScope,
        calendar: Foundation.Calendar = .current
    ) async throws -> EventMoveResult {
        @InjectService var calendarSDK: CalendarCoreGraph
        let (occurrence, editData) = try await calendarSDK.calendarManager.getOccurrenceAndEditData(occurrenceId: occurrenceId)

        var draft = EventDraft(event: occurrence, editData: editData)
        let previousSchedule = draft.schedule(in: calendar)
        switch change {
        case .offset(let offset):
            draft.move(by: offset, calendar: calendar)
        case .schedule(let schedule):
            draft.reschedule(schedule, calendar: calendar)
        }

        try await calendarSDK.calendarManager.updateEvent(
            occurrence: occurrence,
            scope: scope,
            data: editData.replacingBounds(with: draft)
        )
        return EventMoveResult(previousSchedule: previousSchedule, newSchedule: draft.schedule(in: calendar))
    }
}

extension EventDraft {
    mutating func move(by offset: EventMoveOffset, calendar: Foundation.Calendar) {
        let schedule = schedule(in: calendar)
        let start = offset.apply(to: schedule.startDate, calendar: calendar)
        reschedule(schedule.moved(to: start, calendar: calendar), calendar: calendar)
    }

    mutating func reschedule(_ schedule: EventSchedule, calendar: Foundation.Calendar) {
        if allDay && !schedule.isAllDay {
            startTimeZone = startTimeZone ?? .current
            endTimeZone = endTimeZone ?? .current
        }
        allDay = schedule.isAllDay

        if allDay {
            startDate = Self.calendar(in: startTimeZone).startOfSameDay(as: schedule.startDate, in: calendar)
            endDate = Self.calendar(in: endTimeZone).startOfSameDay(as: schedule.endDate, in: calendar)
        } else {
            startDate = schedule.startDate
            endDate = schedule.endDate
        }
    }

    func schedule(in calendar: Foundation.Calendar) -> EventSchedule {
        guard allDay else {
            return EventSchedule(isAllDay: false, startDate: startDate, endDate: endDate)
        }

        return EventSchedule(
            isAllDay: true,
            startDate: calendar.startOfSameDay(as: startDate, in: Self.calendar(in: startTimeZone)),
            endDate: calendar.startOfSameDay(as: endDate, in: Self.calendar(in: endTimeZone))
        )
    }
}

private extension EventDraft {
    static func calendar(in timeZone: TimeZone?) -> Foundation.Calendar {
        var calendar = Foundation.Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone ?? .current
        return calendar
    }
}

private extension Foundation.Calendar {
    func startOfSameDay(as date: Date, in calendar: Foundation.Calendar) -> Date {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return self.date(from: components) ?? startOfDay(for: date)
    }
}

extension EventEditData {
    func replacingBounds(with draft: EventDraft) throws -> EventEditData {
        guard draft.endDate >= draft.startDate else {
            throw EventDraftValidator.ValidationError.invalidDates
        }
        return try doCopy(
            title: title,
            timing: timing.doCopy(
                bounds: draft.sdkTiming().bounds,
                recurrenceRule: timing.recurrenceRule,
                rDates: timing.rDates,
                exDates: timing.exDates
            ),
            location: location,
            description: description_,
            timeBlocking: timeBlocking,
            classification: classification,
            calendarId: calendarId,
            eventColor: eventColor,
            alarms: alarms,
            attendees: attendees,
            organizer: organizer,
            meetRoom: meetRoom
        )
    }
}
