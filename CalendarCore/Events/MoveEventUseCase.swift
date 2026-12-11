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

public struct MoveEventUseCase: Sendable {
    public init() {}

    @discardableResult
    public func execute(
        occurrenceId: String,
        offset: EventMoveOffset,
        scope: RecurrenceScope,
        calendar: Foundation.Calendar = .current
    ) async throws -> EventSchedule {
        return try await update(occurrenceId: occurrenceId, scope: scope) { draft in
            draft.startDate = offset.apply(to: draft.startDate, calendar: calendar)
            draft.endDate = offset.apply(to: draft.endDate, calendar: calendar)
        }
    }

    @discardableResult
    public func execute(occurrenceId: String, schedule: EventSchedule, scope: RecurrenceScope) async throws -> EventSchedule {
        return try await update(occurrenceId: occurrenceId, scope: scope) { draft in
            let becomesTimed = draft.allDay && !schedule.isAllDay
            draft.allDay = schedule.isAllDay
            draft.startDate = schedule.startDate
            draft.endDate = schedule.endDate
            if becomesTimed {
                draft.startTimeZone = draft.startTimeZone ?? .current
                draft.endTimeZone = draft.endTimeZone ?? .current
            }
        }
    }

    @discardableResult
    private func update(
        occurrenceId: String,
        scope: RecurrenceScope,
        change: (inout EventDraft) -> Void
    ) async throws -> EventSchedule {
        @InjectService var calendarSDK: CalendarCoreGraph
        let (occurrence, editData) = try await calendarSDK.calendarManager.getOccurrenceAndEditData(occurrenceId: occurrenceId)

        var draft = EventDraft(event: occurrence, editData: editData)
        let previousSchedule = EventSchedule(isAllDay: draft.allDay, startDate: draft.startDate, endDate: draft.endDate)
        change(&draft)
        draft.anchorCustomRecurrence(editData.timing.recurrenceRule)

        let target = occurrence.targetFor(scope: scope)
        try await calendarSDK.calendarManager.updateEvent(
            target: target,
            data: editData.replacingTiming(with: draft)
        )
        WidgetCenter.shared.reloadAllTimelines()
        return previousSchedule
    }
}

extension EventDraft {
    /// A move only changes the timing: anchors the stored rule on the new start so that it is saved unchanged.
    mutating func anchorCustomRecurrence(_ rule: RecurrenceRule?) {
        guard recurrence == .custom, let rule else { return }
        customRecurrence = CustomRecurrence(rule: rule, startDate: startDate, calendar: recurrenceCalendar)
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
