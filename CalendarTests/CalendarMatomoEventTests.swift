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

@testable import CalendarCore
import Testing

struct CalendarMatomoEventTests {
    @Test
    func eventActionsUseTheirOriginCategoryAndFixedActionName() {
        let origins: [(CalendarMatomoEvent.ViewOrigin, String)] = [
            (.day, "dayViewEventAction"),
            (.multiDays, "multiDaysViewEventAction"),
            (.month, "monthViewEventAction"),
            (.planning, "planningViewEventAction")
        ]

        for (origin, category) in origins {
            let event = CalendarMatomoEvent.eventAction(origin: origin, action: .create)
            #expect(event.category?.displayName == category)
            #expect(event.actionName == "create")
        }
    }

    @Test
    func planningMoveIsNotSentBecauseTheCatalogHasNoPlanningMoveAction() {
        let event = CalendarMatomoEvent.eventAction(origin: .planning, action: .move)

        #expect(event.category == nil)
        #expect(event.actionName == "move")
    }

    @Test
    func multiDayViewsShareTheCatalogViewAction() {
        let event = CalendarMatomoEvent.calendarView(.multiDays)

        #expect(event.category?.displayName == "calendarView")
        #expect(event.actionName == "multiDays")
    }
}
