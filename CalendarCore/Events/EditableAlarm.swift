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

public protocol EditableAlarm: Sendable, Hashable, Identifiable, Comparable where ID: Sendable {
    var action: UIAlarmAction { get }
    var trigger: UIAlarmTrigger { get }

    init(action: UIAlarmAction, trigger: UIAlarmTrigger)

    func with(action: UIAlarmAction, trigger: UIAlarmTrigger) -> Self
}

public extension EditableAlarm {
    static func < (lhs: Self, rhs: Self) -> Bool {
        if lhs.action != rhs.action {
            return lhs.action < rhs.action
        }
        switch (lhs.trigger, rhs.trigger) {
        case (.relative(let left, _), .relative(let right, _)):
            return left < right
        case (.absolute(let left), .absolute(let right)):
            return left < right
        case (.relative, .absolute):
            return true
        case (.absolute, .relative):
            return false
        }
    }
}
