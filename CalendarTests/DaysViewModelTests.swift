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

@testable import CalendarCalendarView
@testable import CalendarCoreUI
import Foundation
import Testing

struct DaysViewModelTests {
    @Test
    func keepsTheLastSelectedLoadedHeaderWhenSelectionMovesOutsideTheInterval() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Zurich"))
        let dayA = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 18)))
        let dayB = try #require(calendar.date(byAdding: .day, value: 1, to: dayA))
        let dayOutsideInterval = try #require(calendar.date(byAdding: .day, value: 4, to: dayA))
        let interval = try DateInterval(
            start: #require(calendar.date(byAdding: .day, value: -3, to: dayA)),
            end: #require(calendar.date(byAdding: .day, value: 3, to: dayA))
        )
        let eventA = UIEventSummary.preview
        let eventB = UIEventSummary.shortPreview
        let model = DaysViewModel()
        model.update(
            DayGroupedEvents(layouts: [:], allDayEvents: [dayA: [eventA], dayB: [eventB]]),
            for: dayA,
            in: interval
        )

        model.select(day: dayB)
        let selectedHeader = model.header(for: dayB)
        #expect(selectedHeader.date == dayB)
        #expect(selectedHeader.events == [eventB])
        #expect(!selectedHeader.isLoading)

        model.select(day: dayOutsideInterval)
        let fallbackHeader = model.header(for: dayOutsideInterval)
        #expect(fallbackHeader.date == dayB)
        #expect(fallbackHeader.events == [eventB])
        #expect(fallbackHeader.isLoading)
    }
}
