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
import Foundation

@Observable
final class DaysViewModel {
    struct Header: Hashable {
        let date: Date
        let events: [UIEventSummary]
        let isLoading: Bool
    }

    private var layouts = [Date: TimelineEventLayout]()
    private var allDayEvents = [Date: [UIEventSummary]]()
    private var observedDay: Date?
    private var loadedInterval: DateInterval?
    private var selectedDay: Date?
    private var lastPresentedHeader: Header?

    func update(_ groupedEvents: DayGroupedEvents, for day: Date, in interval: DateInterval) {
        layouts = groupedEvents.layouts
        allDayEvents = groupedEvents.allDayEvents
        observedDay = day
        loadedInterval = interval

        if let selectedDay {
            if contains(selectedDay, in: interval) {
                lastPresentedHeader = makeHeader(for: selectedDay, isLoading: false)
            }
        } else {
            lastPresentedHeader = makeHeader(for: day, isLoading: false)
        }
    }

    func select(day: Date) {
        selectedDay = day

        if let loadedInterval, contains(day, in: loadedInterval) {
            lastPresentedHeader = makeHeader(for: day, isLoading: false)
        }
    }

    func layout(for date: Date, calendar: Foundation.Calendar) -> TimelineEventLayout? {
        return layouts[date.startOfDay(calendar)]
    }

    func header(for day: Date) -> Header {
        if let loadedInterval, contains(day, in: loadedInterval) {
            return makeHeader(for: day, isLoading: false)
        }
        if let lastPresentedHeader {
            return Header(date: lastPresentedHeader.date, events: lastPresentedHeader.events, isLoading: true)
        }
        if let observedDay {
            return makeHeader(for: observedDay, isLoading: true)
        }
        return makeHeader(for: day, isLoading: false)
    }

    private func makeHeader(for day: Date, isLoading: Bool) -> Header {
        return Header(date: day, events: allDayEvents[day] ?? [], isLoading: isLoading)
    }

    private func contains(_ day: Date, in interval: DateInterval) -> Bool {
        return day >= interval.start && day < interval.end
    }
}
