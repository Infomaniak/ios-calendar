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

    public func observeEventAlarms(accountId: CalendarAccount.ID) -> some AsyncSequence<[DefaultAlarm], Never> {
        @InjectService var calendarSDK: CalendarCoreGraph
        return calendarSDK.settingsManager.observeDefaultReminders(accountId: Int64(accountId)).map { reminders in
            reminders.map { DefaultAlarm(defaultReminder: $0) }
        }
    }

    public func eventAlarms(calendarId: String) async -> [EventAlarmDraft] {
        @InjectService var calendarSDK: CalendarCoreGraph
        for await alarms in calendarSDK.settingsManager.observeDefaultAlarms(calendarId: calendarId) {
            return alarms.map { EventAlarmDraft(eventAlarm: $0) }
        }
        return []
    }

    public func setEventAlarms(_ alarms: [DefaultAlarm], accountId: CalendarAccount.ID) async throws {
        @InjectService var calendarSDK: CalendarCoreGraph
        try await calendarSDK.settingsManager.setDefaultReminders(
            accountId: Int64(accountId),
            reminders: alarms.compactMap(\.sdkValue)
        )
    }

    // TEMPORARY: KMP default reminders do not distinguish all-day events yet, so all-day ones are stored locally.
    // Move them to KMP once it exposes them.
    public func allDayEventAlarms(accountId: CalendarAccount.ID) -> [EventAlarmDraft] {
        guard let data = UserDefaults.shared.data(forKey: allDayKey(for: accountId)),
              let stored = try? JSONDecoder().decode([StoredAlarm].self, from: data)
        else {
            return []
        }
        return stored.map(\.alarmDraft)
    }

    public func setAllDayEventAlarms(_ alarms: [EventAlarmDraft], accountId: CalendarAccount.ID) {
        let stored = alarms.compactMap { StoredAlarm(alarmDraft: $0) }
        UserDefaults.shared.set(try? JSONEncoder().encode(stored), forKey: allDayKey(for: accountId))
    }

    private func allDayKey(for accountId: CalendarAccount.ID) -> String {
        "temporaryAllDayDefaultAlarms-\(accountId)"
    }
}

private struct StoredAlarm: Codable {
    let isEmail: Bool
    let offset: TimeInterval

    var alarmDraft: EventAlarmDraft {
        EventAlarmDraft(action: isEmail ? .email : .display, trigger: .relative(offset: offset, relatedTo: .start))
    }

    init?(alarmDraft: EventAlarmDraft) {
        guard alarmDraft.action.isEditable, case .relative(let offset, .start) = alarmDraft.trigger else { return nil }
        isEmail = alarmDraft.action == .email
        self.offset = offset
    }
}
