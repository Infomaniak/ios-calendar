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

import AsyncAlgorithms
import CalendarCore
import CalendarCoreUI
import Foundation
import InfomaniakDI
import MultiplatformCalendar

enum MonthEventsObserver {
    @concurrent
    static func observe(
        grids: [MonthGrid],
        calendar: Foundation.Calendar,
        onUpdate: @escaping @MainActor @Sendable ([MonthGrid: [MonthWeekLayout]]) -> Void
    ) async {
        let monthsByGrid = grids.reduce(into: [MonthGrid: CalendarCore.YearMonth]()) { result, grid in
            result[grid] = CalendarCore.YearMonth.fromDate(date: grid.monthInterval.start, calendar: calendar)
        }

        let months = monthsByGrid.values.sorted { ($0.year, $0.month) < ($1.year, $1.month) }
        guard let startMonth = months.first, let endMonth = months.last else {
            return
        }

        @InjectService var calendarSDK: CalendarCoreGraph
        for await monthEvents in calendarSDK.calendarManager.observeMonthEvents(
            startMonth: startMonth,
            endMonth: endMonth,
            calendar: calendar
        )._throttle(for: .milliseconds(500)) {
            guard !Task.isCancelled else { return }

            var layouts = [MonthGrid: [MonthWeekLayout]]()
            for (grid, month) in monthsByGrid {
                guard let events = monthEvents[month.toKotlinYearMonth()] else { continue }
                layouts[grid] = events.weeks.map { MonthWeekLayout(weekEvents: $0) }
            }

            guard !Task.isCancelled else { return }
            await onUpdate(layouts)
        }
    }
}

extension CalendarManager {
    func observeMonthEvents(
        startMonth: CalendarCore.YearMonth,
        endMonth: CalendarCore.YearMonth,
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
        case 1:
            return .sunday
        case 3:
            return .tuesday
        case 4:
            return .wednesday
        case 5:
            return .thursday
        case 6:
            return .friday
        case 7:
            return .saturday
        default:
            return .monday
        }
    }
}
