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
import CalendarCoreUI
import DesignSystem
import Observation
import SwiftUI

struct DayPager: View {
    @Environment(\.calendar) private var calendar
    @Environment(DaysViewModel.self) private var viewModel

    @Binding var selectedDate: Date

    private var header: DaysViewModel.Header {
        viewModel.header(for: calendar.startOfDay(for: selectedDate))
    }

    var body: some View {
        CalendarPeriodPager(component: .day, date: $selectedDate) { date in
            DayView(date: date)
        }
        .additionalSafeAreaBarView(id: header.date, version: header) {
            DayHeaderView(events: header.events, date: header.date)
                .padding(.horizontal, value: .medium)
                .allowsHitTesting(!header.isLoading)
        }
    }
}

struct DaysView: View {
    @Environment(\.calendar) private var calendar
    @Environment(MainViewState.self) private var mainViewState

    @State private var viewModel = DaysViewModel()

    var body: some View {
        @Bindable var mainViewState = mainViewState

        DayPager(selectedDate: $mainViewState.selectedDate)
            .environment(viewModel)
        #if canImport(UIKit)
            .overlay { EventDragRegion(region: \.grid) }
        #endif
            .edgePagingDropZones(component: .day, date: $mainViewState.selectedDate)
            .sensoryFeedback(trigger: mainViewState.selectedDate) { oldValue, newValue in
                guard !calendar.isDate(oldValue, inSameDayAs: newValue) else { return nil }
                return .selection
            }
            .onChange(of: mainViewState.selectedDate) { _, selectedDate in
                viewModel.select(day: selectedDate.startOfDay(calendar))
            }
            .task(id: mainViewState.selectedDate) {
                await observeEventsAt(date: mainViewState.selectedDate, in: calendar)
            }
    }

    private func observeEventsAt(date: Date, in calendar: Foundation.Calendar) async {
        let centerDate = date.startOfDay(calendar)
        let startDate = calendar.date(byAdding: .day, value: -3, to: centerDate) ?? centerDate
        let endDate = calendar.date(byAdding: .day, value: 3, to: centerDate) ?? centerDate

        let interval = DateInterval(start: startDate, end: endDate)
        await DayEventsObserver.observe(in: interval, calendar: calendar) { [viewModel] groupedEvents in
            viewModel.update(groupedEvents, for: centerDate, in: interval)
        }
    }
}

#Preview {
    DaysView()
}
