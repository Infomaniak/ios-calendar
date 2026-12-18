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

import CalendarCore
import Foundation

extension CalendarViewMode {
    var spanLayout: MultipleDaysLayout? {
        switch self {
        case .week:
            return .week
        case .threeDays:
            return .threeDays
        case .planning, .day, .month:
            return nil
        }
    }

    var miniCalendarHeaderConfiguration: MiniCalendarHeaderConfiguration {
        switch self {
        case .planning, .day:
            return MiniCalendarHeaderConfiguration(collapsed: .week, expanded: .miniCalendarAndMonthPicker())
        case .week:
            return MiniCalendarHeaderConfiguration(
                collapsed: .multipleDays(.week),
                expanded: .miniCalendarAndMonthPicker(spanLayout: spanLayout)
            )
        case .threeDays:
            return MiniCalendarHeaderConfiguration(
                collapsed: .multipleDays(.threeDays),
                expanded: .miniCalendarAndMonthPicker(spanLayout: spanLayout)
            )
        case .month:
            return MiniCalendarHeaderConfiguration(collapsed: .none, expanded: .monthPicker)
        }
    }
}
