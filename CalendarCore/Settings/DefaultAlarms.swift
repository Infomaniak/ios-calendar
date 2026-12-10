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
@preconcurrency import MultiplatformCalendar

public struct DefaultAlarms: Sendable, Hashable {
    public static let empty = DefaultAlarms(eventAlarms: [], allDayEventAlarms: [])

    public var eventAlarms: [EventAlarmDraft]
    public var allDayEventAlarms: [EventAlarmDraft]

    public init(eventAlarms: [EventAlarmDraft], allDayEventAlarms: [EventAlarmDraft]) {
        self.eventAlarms = eventAlarms
        self.allDayEventAlarms = allDayEventAlarms
    }

    public func alarms(allDay: Bool) -> [EventAlarmDraft] {
        allDay ? allDayEventAlarms : eventAlarms
    }
}

// TEMPORARY: stands in for the KMP default alarms API, which is not available yet.
// Default alarms are only stored locally in UserDefaults; delete this type once KMP exposes them.
public struct TemporaryDefaultAlarmsManager: Sendable {
    public init() {}

    public func defaultAlarms(accountId: CalendarAccount.ID) async -> DefaultAlarms {
        guard let data = UserDefaults.shared.data(forKey: key(for: accountId)),
              let stored = try? JSONDecoder().decode(StoredDefaultAlarms.self, from: data)
        else {
            return .empty
        }
        return DefaultAlarms(
            eventAlarms: stored.eventAlarms.map(\.alarmDraft),
            allDayEventAlarms: stored.allDayEventAlarms.map(\.alarmDraft)
        )
    }

    public func setDefaultAlarms(_ defaultAlarms: DefaultAlarms, accountId: CalendarAccount.ID) async {
        let stored = StoredDefaultAlarms(
            eventAlarms: defaultAlarms.eventAlarms.compactMap { StoredAlarm(alarmDraft: $0) },
            allDayEventAlarms: defaultAlarms.allDayEventAlarms.compactMap { StoredAlarm(alarmDraft: $0) }
        )
        UserDefaults.shared.set(try? JSONEncoder().encode(stored), forKey: key(for: accountId))
    }

    private func key(for accountId: CalendarAccount.ID) -> String {
        "temporaryDefaultAlarms-\(accountId)"
    }
}

private struct StoredDefaultAlarms: Codable {
    let eventAlarms: [StoredAlarm]
    let allDayEventAlarms: [StoredAlarm]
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
