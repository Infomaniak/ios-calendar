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
import DesignSystem
import ESDSFoundation
import SwiftUI

struct MonthHeaderView: View {
    @Environment(\.calendar) private var calendar
    @Environment(MiniCalendarViewModel.self) private var viewModel

    let referenceDate: Date
    var spanInterval: DateInterval?
    @Binding var selectedDate: Date

    private var daySpan: DaySpan {
        DaySpan(interval: spanInterval, calendar: calendar)
    }

    var body: some View {
        if let grid = MonthGrid(month: referenceDate, calendar: calendar) {
            Grid(horizontalSpacing: DayCellView.horizontalSpacing, verticalSpacing: 0) {
                ForEach(grid.weeks, id: \.self) { week in
                    GridRow {
                        ForEach(week, id: \.self) { date in
                            cell(for: date)
                        }
                    }
                }
            }
            .background {
                DaySpanBackgroundView(rowColumns: daySpan.rowColumns(
                    gridStart: calendar.weekStart(for: grid.monthInterval.start),
                    rowCount: grid.weeks.count
                ))
            }
            .padding(.horizontal, value: .small)
        }
    }

    private func cell(for date: Date) -> some View {
        Button {
            CalendarMatomoEvent.calendarNavigation(.selectDate).track()
            selectedDate = calendar.startOfDay(for: date)
        } label: {
            DayCellView(
                date: date,
                isSelected: calendar.isDate(date, inSameDayAs: selectedDate),
                isInSpan: daySpan.contains(date),
                eventDots: viewModel.eventDots(for: date, calendar: calendar)
            )
            .opacity(calendar.isDate(date, equalTo: referenceDate, toGranularity: .month) ? 1 : 0.5)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    @Previewable @State var selectedDate = Date()
    MonthHeaderView(
        referenceDate: Calendar.current.monthStart(for: .now),
        selectedDate: $selectedDate
    )
    .environment(MiniCalendarViewModel())
}
