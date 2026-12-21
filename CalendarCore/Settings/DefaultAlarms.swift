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

public struct DefaultAlarm: EditableAlarm {
    public enum ID: Sendable, Hashable {
        case new(UUID)
        case existing(String)
    }

    public let id: ID
    public let action: UIAlarmAction
    public let trigger: UIAlarmTrigger

    public init(action: UIAlarmAction, trigger: UIAlarmTrigger) {
        self.init(id: .new(UUID()), action: action, trigger: trigger)
    }

    private init(id: ID, action: UIAlarmAction, trigger: UIAlarmTrigger) {
        self.id = id
        self.action = action
        self.trigger = trigger
    }

    public func with(action: UIAlarmAction, trigger: UIAlarmTrigger) -> DefaultAlarm {
        DefaultAlarm(id: id, action: action, trigger: trigger)
    }
}

public extension DefaultAlarm {
    init(defaultReminder: DefaultReminder) {
        if let reminderId = defaultReminder.idValue {
            id = .existing(reminderId)
        } else {
            id = .new(UUID())
        }
        action = UIAlarmAction(alarmAction: defaultReminder.action)
        trigger = .relative(offset: -KotlinDuration.timeInterval(fromRawValue: defaultReminder.offset), relatedTo: .start)
    }

    var sdkValue: DefaultReminder? {
        guard action.isEditable, case .relative(let offset, .start) = trigger, offset <= 0 else { return nil }

        let reminderId: String?
        if case .existing(let existingId) = id {
            reminderId = existingId
        } else {
            reminderId = nil
        }

        return DefaultReminder(
            id: reminderId,
            action: action.sdkValue,
            offset: KotlinDuration.rawValue(fromTimeInterval: -offset)
        )
    }
}
