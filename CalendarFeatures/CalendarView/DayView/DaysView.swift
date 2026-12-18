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

@Observable
final class DaysViewModel {
    struct Header: Hashable {
        let date: Date
        let events: [UIEventSummary]
        // periphery:ignore - Read by the synthesized Hashable conformance.
        let isLoading: Bool
    }

    private var events = [Date: [UIEventSummary]]()
    private var allDayEvents = [Date: [UIEventSummary]]()
    private var observedDay: Date?
    private var loadedInterval: DateInterval?

    func update(_ groupedEvents: DayGroupedEvents, for day: Date, in interval: DateInterval) {
        events = groupedEvents.events
        allDayEvents = groupedEvents.allDayEvents
        observedDay = day
        loadedInterval = interval
    }

    func events(for date: Date, calendar: Foundation.Calendar) -> [UIEventSummary] {
        return events[date.startOfDay(calendar)] ?? []
    }

    func header(for day: Date) -> Header {
        if let observedDay, let loadedInterval, day < loadedInterval.start || day >= loadedInterval.end {
            return Header(date: observedDay, events: allDayEvents[observedDay] ?? [], isLoading: true)
        }
        return Header(date: day, events: allDayEvents[day] ?? [], isLoading: false)
    }
}

struct DayPager: View {
    @Environment(\.calendar) private var calendar
    @Environment(DaysViewModel.self) private var viewModel

    @Binding var selectedDate: Date

    var body: some View {
        let header = viewModel.header(for: calendar.startOfDay(for: selectedDate))

        CalendarPeriodPager(
            component: .day,
            date: $selectedDate
        ) { date in
            DayView(date: date)
        }
        .additionalSafeAreaBarView(id: header.date, version: header) {
            DayHeaderView(events: header.events, date: header.date)
                .padding(.horizontal, value: .medium)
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
            .edgePagingDropZones(component: .day, date: $mainViewState.selectedDate)
            .sensoryFeedback(trigger: mainViewState.selectedDate) { oldValue, newValue in
                guard !calendar.isDate(oldValue, inSameDayAs: newValue) else {
                    return nil
                }
                return .selection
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
