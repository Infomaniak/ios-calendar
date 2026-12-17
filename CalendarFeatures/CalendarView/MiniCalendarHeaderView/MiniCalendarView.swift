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
import DesignSystem
import InfomaniakDI
import MultiplatformCalendar
import Observation
import SwiftUI

@Observable
final class MiniCalendarViewModel {
    var datesWithEventDots = [Date: [Color]]()

    func eventDots(for date: Date, calendar: Foundation.Calendar) -> [Color] {
        return datesWithEventDots[calendar.startOfDay(for: date)] ?? []
    }
}

public struct MiniCalendarView: View {
    public enum DisplayMode {
        case month
        case week

        var referenceDateInterval: Foundation.Calendar.Component {
            switch self {
            case .month:
                return .month
            case .week:
                return .weekOfYear
            }
        }

        func referenceDate(for date: Date, calendar: Foundation.Calendar) -> Date {
            calendar.dateInterval(of: referenceDateInterval, for: date)?.start ?? calendar.startOfDay(for: date)
        }
    }

    @Environment(\.calendar) private var calendar

    @Binding var selectedDate: Date

    let displayMode: DisplayMode
    let spanLayout: MultipleDaysLayout?

    public init(selectedDate: Binding<Date>, displayMode: DisplayMode) {
        self.init(selectedDate: selectedDate, displayMode: displayMode, spanLayout: nil)
    }

    init(selectedDate: Binding<Date>, displayMode: DisplayMode, spanLayout: MultipleDaysLayout?) {
        _selectedDate = selectedDate
        self.displayMode = displayMode
        self.spanLayout = spanLayout
    }

    public var body: some View {
        VStack(spacing: 0) {
            DayOfWeekView()
            MiniCalendarDatesView(displayMode: displayMode, spanLayout: spanLayout, selectedDate: $selectedDate)
        }
        .modifier(MiniCalendarEventDotsModifier(
            referenceDate: displayMode.referenceDate(for: selectedDate, calendar: calendar)
        ))
    }
}

struct MiniCalendarDatesView: View {
    @Environment(\.calendar) private var calendar

    let displayMode: MiniCalendarView.DisplayMode
    var spanLayout: MultipleDaysLayout?

    @Binding var selectedDate: Date

    var body: some View {
        VStack(spacing: 0) {
            MiniCalendarPager(
                displayMode: displayMode,
                spanInterval: spanLayout?.visibleInterval(for: selectedDate, calendar: calendar),
                selectedDate: $selectedDate
            )

            if displayMode == .month {
                MonthPickerView(selectedDate: $selectedDate)
            }
        }
    }
}

struct MiniCalendarEventDotsModifier: ViewModifier {
    @Environment(\.calendar) private var calendar

    @State private var viewModel = MiniCalendarViewModel()

    let referenceDate: Date

    func body(content: Content) -> some View {
        content
            .environment(viewModel)
            .task(id: referenceDate) {
                await updateCalendarDotsFor(date: referenceDate, calendar: calendar)
            }
    }

    @concurrent
    private func updateCalendarDotsFor(date: Date, calendar: Foundation.Calendar) async {
        guard let previousMonthDate = calendar.date(byAdding: .month, value: -2, to: date),
              let nextMonthDate = calendar.date(byAdding: .month, value: 2, to: date),
              let previousYearMonth = YearMonth.fromDate(date: previousMonthDate, calendar: calendar),
              let nextYearMonth = YearMonth.fromDate(date: nextMonthDate, calendar: calendar) else {
            return
        }

        @InjectService var calendarSDK: CalendarCoreGraph
        for await colorsByDay in calendarSDK.calendarManager.observeMonthlyDotColors(
            startMonth: previousYearMonth,
            endMonth: nextYearMonth
        )._throttle(for: .milliseconds(500)) {
            guard !Task.isCancelled else { return }

            let datesWithEventDots: [Date: [Color]] = Dictionary(
                uniqueKeysWithValues: colorsByDay.compactMap { dayDate, visibleColors in
                    guard let date = calendar.date(from: .init(
                        year: Int(dayDate.year),
                        month: Int(dayDate.month.number),
                        day: Int(dayDate.day)
                    )) else { return nil }

                    let colors = visibleColors.map { Color(argb: $0.sourceColor) }
                    let startOfDayDate = calendar.startOfDay(for: date)
                    return (startOfDayDate, colors)
                }
            )

            guard !Task.isCancelled else { return }
            await MainActor.run {
                viewModel.datesWithEventDots = datesWithEventDots
            }
        }
    }
}

#Preview {
    @Previewable @State var selectedDate = Date()
    MiniCalendarView(selectedDate: $selectedDate, displayMode: .week)
}
