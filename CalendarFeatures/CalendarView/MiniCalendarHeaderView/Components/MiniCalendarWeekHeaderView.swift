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

struct MiniCalendarWeekHeaderView: View {
    @Environment(\.calendar) private var calendar
    @Environment(MiniCalendarViewModel.self) private var viewModel

    let referenceDate: Date
    var spanInterval: DateInterval?
    @Binding var selectedDate: Date

    private var daySpan: DaySpan {
        DaySpan(interval: spanInterval, calendar: calendar)
    }

    var body: some View {
        Grid(alignment: .center, horizontalSpacing: DayCellView.horizontalSpacing, verticalSpacing: 0) {
            GridRow {
                ForEach(0 ..< 7, id: \.self) { column in
                    ZStack {
                        if let dayDate = calendar.date(byAdding: .day, value: column, to: referenceDate) {
                            Button {
                                CalendarMatomoEvent.calendarNavigation(.selectDate).track()
                                selectedDate = calendar.startOfDay(for: dayDate)
                            } label: {
                                DayCellView(
                                    date: dayDate,
                                    isSelected: calendar.isDate(dayDate, inSameDayAs: selectedDate),
                                    isInSpan: daySpan.contains(dayDate),
                                    eventDots: viewModel.eventDots(for: dayDate, calendar: calendar)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .background {
            DaySpanBackgroundView(rowColumns: daySpan.rowColumns(gridStart: referenceDate, rowCount: 1))
        }
        .padding(.horizontal, value: .small)
    }
}

#Preview {
    @Previewable @State var selectedDate = Date()
    MiniCalendarWeekHeaderView(
        referenceDate: Calendar.current.weekStart(for: .now),
        selectedDate: $selectedDate
    )
    .environment(MiniCalendarViewModel())
}
