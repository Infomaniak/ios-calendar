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

import SwiftUI

struct MiniCalendarPager: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.calendar) private var calendar

    let displayMode: MiniCalendarView.DisplayMode
    let spanInterval: DateInterval?

    @Binding var selectedDate: Date

    var body: some View {
        let weekCount = calendar.range(of: .weekOfMonth, in: .month, for: selectedDate)?.count ?? 1
        let height = CGFloat(displayMode == .month ? weekCount : 1) * DayCellView.maxHeight

        CalendarPeriodPager(
            component: displayMode.referenceDateInterval,
            date: displayedDate
        ) { date in
            switch displayMode {
            case .month:
                MonthHeaderView(referenceDate: date, spanInterval: spanInterval, selectedDate: $selectedDate)
                    .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
            case .week:
                MiniCalendarWeekHeaderView(referenceDate: date, spanInterval: spanInterval, selectedDate: $selectedDate)
            }
        }
        .modifier(HeightModifier(height: height))
        .animation(reduceMotion || displayMode == .week ? nil : .smooth, value: weekCount)
    }

    /// Both containers measure the pager, so they need its interpolated height on every frame.
    @Animatable
    struct HeightModifier: ViewModifier {
        var height: CGFloat

        func body(content: Content) -> some View {
            content.frame(height: height, alignment: .top)
        }
    }

    /// Derived from `selectedDate`, which stays the single source of truth: paging moves the selection.
    private var displayedDate: Binding<Date> {
        Binding {
            displayMode.referenceDate(for: selectedDate, calendar: calendar)
        } set: { newReferenceDate in
            let component = displayMode.referenceDateInterval
            let currentReferenceDate = displayMode.referenceDate(for: selectedDate, calendar: calendar)
            guard let offset = calendar.dateComponents([component], from: currentReferenceDate, to: newReferenceDate)
                .value(for: component),
                offset != 0,
                let date = calendar.date(byAdding: component, value: offset, to: selectedDate) else {
                return
            }

            selectedDate = date
        }
    }
}
