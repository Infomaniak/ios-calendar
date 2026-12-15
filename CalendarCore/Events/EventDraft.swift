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
import MultiplatformCalendar

public struct EventDraft: Hashable, Equatable, Sendable {
    public var calendarId: String?

    public var title: String
    public var description: String
    public var location: EventLocation?

    public var meetRoomUrl: String?

    public var allDay: Bool
    public var startDate: Date
    public var startTimeZone: TimeZone?
    public var endDate: Date
    public var endTimeZone: TimeZone?

    public var recurrence: EventRecurrence
    /// Custom rule edited by the user. `nil` keeps the original rule untouched.
    public var customRecurrence: CustomRecurrence?

    public var attendees: [Attendee]
    public var organizer: Organizer?

    public var alarms: [EventAlarmDraft]

    public var isOccupied: Bool
    public var isPrivate: Bool

    public var colorArgb: Int32?

    public init(
        calendarId: String? = nil,
        title: String = "",
        description: String = "",
        location: EventLocation? = nil,
        meetRoomUrl: String? = nil,
        allDay: Bool = false,
        startDate: Date,
        startTimeZone: TimeZone? = .current,
        endDate: Date,
        endTimeZone: TimeZone? = .current,
        recurrence: EventRecurrence = .none,
        customRecurrence: CustomRecurrence? = nil,
        attendees: [Attendee] = [],
        organizer: Organizer? = nil,
        alarms: [EventAlarmDraft] = [],
        isOccupied: Bool = true,
        isPrivate: Bool = false,
        colorArgb: Int32? = nil
    ) {
        self.calendarId = calendarId
        self.title = title
        self.description = description
        self.location = location
        self.meetRoomUrl = meetRoomUrl
        self.allDay = allDay
        self.startDate = startDate
        self.startTimeZone = startTimeZone
        self.endDate = endDate
        self.endTimeZone = endTimeZone
        self.recurrence = recurrence
        self.customRecurrence = customRecurrence
        self.attendees = attendees
        self.organizer = organizer
        self.alarms = alarms
        self.isOccupied = isOccupied
        self.isPrivate = isPrivate
        self.colorArgb = colorArgb
    }
}

public extension EventDraft {
    init(event: Event, editData: EventEditData) {
        self.init(
            editData: editData,
            calendarId: event.calendarIdValue,
            attendees: event.attendees,
            alarms: event.alarms,
            classification: event.classification,
            sourceColor: event.colors.sourceColor
        )
    }

    internal init(
        editData: EventEditData,
        calendarId: String,
        attendees: [Attendee],
        alarms: [EventAlarm],
        classification: Classification,
        sourceColor: Int32
    ) {
        self = EventDraft(
            calendarId: calendarId,
            title: editData.title,
            description: editData.description_ ?? "",
            location: EventLocation(location: editData.location),
            meetRoomUrl: editData.meetRoom?.url,
            allDay: editData.timing.isAllDay,
            startDate: editData.timing.startInstantLocal().toNSDate(),
            startTimeZone: editData.timing.startTimeZone,
            endDate: editData.timing.endInstantLocal().toNSDate(),
            endTimeZone: editData.timing.endTimeZone,
            recurrence: EventRecurrence(timing: editData.timing),
            attendees: attendees,
            organizer: editData.organizer,
            alarms: alarms.map { EventAlarmDraft(eventAlarm: $0) },
            isOccupied: editData.timeBlocking != .doesNotBlock,
            isPrivate: classification == .private,
            colorArgb: editData.eventColor == nil ? nil : sourceColor
        )

        if recurrence == .custom, let rule = editData.timing.recurrenceRule {
            customRecurrence = CustomRecurrence(rule: rule, startDate: startDate, calendar: recurrenceCalendar)
        }
    }

    /// Gregorian calendar in the start time zone, used to anchor recurrence rules on DTSTART.
    var recurrenceCalendar: Foundation.Calendar {
        var calendar = Foundation.Calendar(identifier: .gregorian)
        calendar.locale = .current
        calendar.timeZone = startTimeZone ?? .current
        return calendar
    }

    static func empty() -> EventDraft {
        let startDate = Date()

        return EventDraft(
            startDate: startDate,
            endDate: startDate.addingTimeInterval(UserDefaults.shared.defaultEventDuration.timeInterval)
        )
    }

    static func new(selectedDate: Date, calendar: Foundation.Calendar = .current) -> EventDraft {
        let startDate: Date
        if calendar.isDateInToday(selectedDate) {
            let currentHour = calendar.dateInterval(of: .hour, for: .now)?.start ?? .now
            startDate = calendar.date(byAdding: .hour, value: 1, to: currentHour) ?? .now
        } else {
            let startOfDay = calendar.startOfDay(for: selectedDate)
            startDate = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: startOfDay) ?? startOfDay
        }

        return EventDraft(
            startDate: startDate,
            endDate: startDate.addingTimeInterval(UserDefaults.shared.defaultEventDuration.timeInterval)
        )
    }

    mutating func replaceOrganizer(with newOrganizer: Organizer) {
        guard let previousOrganizer = organizer else { return }

        let previousEmail = previousOrganizer.email.lowercased()
        let newEmail = newOrganizer.email.lowercased()

        guard previousEmail != newEmail else { return }

        organizer = newOrganizer

        if !attendees.contains(where: { $0.email.lowercased() == newEmail }),
           let organizerIndex = attendees.firstIndex(where: { $0.email.lowercased() == previousEmail }) {
            attendees[organizerIndex] = Attendee(organizer: newOrganizer)
        }
    }

    func toEventEditData(
        preserving originalData: EventEditData? = nil,
        preservingTiming originalTiming: EventTiming? = nil,
        meetRoom: MeetRoom? = nil
    ) throws -> EventEditData {
        guard let calendarId, !calendarId.isEmpty else {
            throw EventDraftValidator.ValidationError.missingCalendar
        }

        return try EventEditData(
            title: title,
            timing: sdkTiming(preserving: originalTiming ?? originalData?.timing),
            location: location?.sdkValue,
            description: description,
            timeBlocking: originalData.map {
                isOccupied == ($0.timeBlocking != .doesNotBlock) ? $0.timeBlocking : (isOccupied ? .blocks : .doesNotBlock)
            } ?? (isOccupied ? .blocks : .doesNotBlock),
            classification: isPrivate ? .private : .public,
            calendarId: calendarId,
            eventColor: colorArgb,
            alarms: AlarmListEditReplace(alarms: alarms.map { $0.sdkValue }),
            attendees: attendees.map {
                AttendeeEdit(email: $0.email, displayName: $0.displayName, type: $0.type, role: $0.role)
            },
            organizer: organizer ?? originalData?.organizer,
            meetRoom: meetRoom
        )
    }

    func sdkTiming(preserving originalTiming: EventTiming? = nil) throws -> EventTiming {
        let startZone = (startTimeZone ?? .current).toKotlinTimeZone()
        let endZone = (endTimeZone ?? .current).toKotlinTimeZone()
        let start = try localDateTime(startDate, in: startZone)
        let end = try localDateTime(endDate, in: endZone)
        let bounds: any EventBounds
        if allDay {
            bounds = EventBoundsAllDay(start: start.date, end: end.date)
        } else if startTimeZone == nil && endTimeZone == nil {
            bounds = EventBoundsFloating(start: start, end: end)
        } else {
            bounds = EventBoundsZoned(
                start: ZonedWallClock(wallClock: start, timeZone: startZone),
                end: ZonedWallClock(wallClock: end, timeZone: endZone)
            )
        }
        let isRecurring = recurrence != .none
        return EventTiming(
            bounds: bounds,
            recurrenceRule: sdkRecurrenceRule(preserving: originalTiming?.recurrenceRule),
            rDates: isRecurring ? originalTiming?.rDates ?? [] : [],
            exDates: isRecurring ? originalTiming?.exDates ?? [] : []
        )
    }

    func localizedCustomRecurrenceDescription() async -> String? {
        guard let customRecurrence else { return nil }

        let startZone = (startTimeZone ?? .current).toKotlinTimeZone()
        guard let start = try? localDateTime(startDate, in: startZone) else { return nil }

        let rule = customRecurrence.sdkValue(startDate: startDate, calendar: recurrenceCalendar, allDay: allDay)
        return try? await rule.toLocalizedString(start: start, timeZone: startTimeZone == nil ? nil : startZone)
    }

    private func sdkRecurrenceRule(preserving originalRule: RecurrenceRule?) -> RecurrenceRule? {
        guard recurrence == .custom, let customRecurrence else {
            return recurrence.sdkValue(preserving: originalRule)
        }

        if let originalRule,
           CustomRecurrence(rule: originalRule, startDate: startDate, calendar: recurrenceCalendar) == customRecurrence {
            return originalRule
        }
        return customRecurrence.sdkValue(startDate: startDate, calendar: recurrenceCalendar, allDay: allDay)
    }

    private func localDateTime(_ date: Date, in timeZone: MultiplatformCalendar.TimeZone) throws -> LocalDateTime {
        guard let milliseconds = Int64(exactly: (date.timeIntervalSince1970 * 1000).rounded(.towardZero)) else {
            throw EventDraftValidator.ValidationError.invalidDates
        }

        let instant = KotlinInstant.companion.fromEpochMilliseconds(epochMilliseconds: milliseconds)
        let local = timeZone.toLocalDateTime(instant)
        guard allDay else { return local }
        return LocalDateTime(
            year: local.year,
            month: local.month,
            day: local.day,
            hour: 0,
            minute: 0,
            second: 0,
            nanosecond: 0
        )
    }
}
