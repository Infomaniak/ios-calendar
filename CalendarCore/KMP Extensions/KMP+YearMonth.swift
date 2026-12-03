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

public extension YearMonth {
    func toKotlinYearMonth() -> MultiplatformCalendar.YearMonth {
        .init(year: Int32(year), month: Int32(month))
    }
}

public extension CalendarManager {
    func observeMonthlyDotColors(startMonth: YearMonth, endMonth: YearMonth) -> SkieSwiftFlow<[LocalDate: [DotColor]]> {
        observeMonthlyDotColors(startMonth: startMonth.toKotlinYearMonth(), endMonth: endMonth.toKotlinYearMonth())
    }

    func observeMonthEvents(
        startMonth: YearMonth,
        endMonth: YearMonth,
        calendar: Foundation.Calendar
    ) -> SkieSwiftFlow<[MultiplatformCalendar.YearMonth: MonthEvents]> {
        observeMonthEvents(
            startMonth: startMonth.toKotlinYearMonth(),
            endMonth: endMonth.toKotlinYearMonth(),
            weekStart: calendar.kotlinFirstWeekday
        )
    }
}

private extension Foundation.Calendar {
    var kotlinFirstWeekday: DayOfWeek {
        switch firstWeekday {
        case 1: .sunday
        case 3: .tuesday
        case 4: .wednesday
        case 5: .thursday
        case 6: .friday
        case 7: .saturday
        default: .monday
        }
    }
}
