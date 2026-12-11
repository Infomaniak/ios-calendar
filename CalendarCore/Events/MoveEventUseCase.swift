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
import WidgetKit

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
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: start),
            to: calendar.startOfDay(for: newStart)
        ).day ?? 0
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
}

public struct EventMoveResult: Equatable, Sendable {
    public let previousSchedule: EventSchedule
    public let newSchedule: EventSchedule

    public init(previousSchedule: EventSchedule, newSchedule: EventSchedule) {
        self.previousSchedule = previousSchedule
        self.newSchedule = newSchedule
    }
}

public struct MoveEventUseCase: Sendable {
    public init() {}

    @discardableResult
    public func execute(
        occurrenceId: String,
        offset: EventMoveOffset,
        scope: RecurrenceScope,
        calendar: Foundation.Calendar = .current
    ) async throws -> EventMoveResult {
        return try await update(occurrenceId: occurrenceId, scope: scope, calendar: calendar) { draft in
            draft.move(by: offset, calendar: calendar)
        }
    }

    /// All-day schedules are expressed as start of days in `calendar`.
    @discardableResult
    public func execute(
        occurrenceId: String,
        schedule: EventSchedule,
        scope: RecurrenceScope,
        calendar: Foundation.Calendar = .current
    ) async throws -> EventMoveResult {
        return try await update(occurrenceId: occurrenceId, scope: scope, calendar: calendar) { draft in
            draft.reschedule(schedule, calendar: calendar)
        }
    }

    @discardableResult
    private func update(
        occurrenceId: String,
        scope: RecurrenceScope,
        calendar: Foundation.Calendar,
        change: (inout EventDraft) -> Void
    ) async throws -> EventMoveResult {
        @InjectService var calendarSDK: CalendarCoreGraph
        let (occurrence, editData) = try await calendarSDK.calendarManager.getOccurrenceAndEditData(occurrenceId: occurrenceId)

        var draft = EventDraft(event: occurrence, editData: editData)
        let previousSchedule = draft.schedule(in: calendar)
        change(&draft)
        draft.anchorCustomRecurrence(editData.timing.recurrenceRule)

        let target = occurrence.targetFor(scope: scope)
        try await calendarSDK.calendarManager.updateEvent(
            target: target,
            data: editData.replacingTiming(with: draft)
        )
        WidgetCenter.shared.reloadAllTimelines()
        return EventMoveResult(previousSchedule: previousSchedule, newSchedule: draft.schedule(in: calendar))
    }
}

extension EventDraft {
    /// Moves the event by `offset`. All-day dates are moved in the time zone `sdkTiming` saves them in.
    mutating func move(by offset: EventMoveOffset, calendar: Foundation.Calendar) {
        startDate = offset.apply(to: startDate, calendar: allDay ? Self.calendar(in: startTimeZone) : calendar)
        endDate = offset.apply(to: endDate, calendar: allDay ? Self.calendar(in: endTimeZone) : calendar)
    }

    /// Applies `schedule`, whose all-day dates are start of days in `calendar`.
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

    /// Current schedule, with all-day dates expressed as start of days in `calendar`.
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

    /// A move only changes the timing: anchors the stored rule on the new start so that it is saved unchanged.
    mutating func anchorCustomRecurrence(_ rule: RecurrenceRule?) {
        guard recurrence == .custom, let rule else { return }
        customRecurrence = CustomRecurrence(rule: rule, startDate: startDate, calendar: recurrenceCalendar)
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
    /// Start of the day, in this calendar, that has the same year, month and day as `date` in `calendar`.
    func startOfSameDay(as date: Date, in calendar: Foundation.Calendar) -> Date {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return self.date(from: components) ?? startOfDay(for: date)
    }
}

extension EventEditData {
    func replacingTiming(with draft: EventDraft) throws -> EventEditData {
        return try doCopy(
            title: title,
            timing: draft.sdkTiming(preserving: timing),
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
