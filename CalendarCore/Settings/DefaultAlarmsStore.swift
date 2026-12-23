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
@preconcurrency import MultiplatformCalendar

public struct DefaultAlarmsStore: Sendable {
    public init() {}

    public func observeAlarms(accountId: CalendarAccount.ID, isAllDay: Bool) -> some AsyncSequence<[DefaultAlarm], Never> {
        @InjectService var calendarSDK: CalendarCoreGraph
        return calendarSDK.settingsManager.observeDefaultReminders(accountId: Int64(accountId), isAllDay: isAllDay)
            .map { reminders in
                reminders.map { DefaultAlarm(defaultReminder: $0) }
            }
    }

    public func alarms(calendarId: String, isAllDay: Bool) async -> [EventAlarmDraft] {
        @InjectService var calendarSDK: CalendarCoreGraph
        for await alarms in calendarSDK.settingsManager.observeDefaultAlarms(calendarId: calendarId, isAllDay: isAllDay) {
            return alarms.map { EventAlarmDraft(eventAlarm: $0) }
        }
        return []
    }

    public func setAlarms(_ alarms: [DefaultAlarm], accountId: CalendarAccount.ID, isAllDay: Bool) async throws {
        @InjectService var calendarSDK: CalendarCoreGraph
        try await calendarSDK.settingsManager.setDefaultReminders(
            accountId: Int64(accountId),
            reminders: alarms.compactMap(\.sdkValue),
            isAllDay: isAllDay
        )
    }
}
