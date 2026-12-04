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

import CalendarCoreUI
import DesignSystem
import ESDSCalendar
import SwiftUI

struct PlanningDayHeaderView: View {
    @Environment(\.calendar) private var calendar
    @Environment(MainViewState.self) private var mainViewState

    let date: Date

    private var isToday: Bool {
        calendar.isDateInToday(date)
    }

    private var isSelected: Bool {
        calendar.isDate(date, inSameDayAs: mainViewState.selectedDate)
    }

    var body: some View {
        VStack(spacing: IKPadding.micro) {
            Text(date, format: .dateTime.weekday(.abbreviated))
                .textCase(.uppercase)
                .font(.caption)

            Text(date, format: .dateTime.day())
                .font(.title3)
                .fontWeight(isToday ? .semibold : .regular)
                .padding(value: .micro)
                .daySelectionStyle(isToday: isToday, isSelected: isSelected)
        }
        .foregroundStyle(isToday ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
        .padding(.top, value: .mini)
        .padding(.leading, value: .medium)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    let tomorrow = Date().addingTimeInterval(86400)
    HStack {
        VStack {
            PlanningDayHeaderView(date: Date())
            PlanningDayHeaderView(date: tomorrow)
        }
        .environment(MainViewState())
        VStack {
            PlanningDayHeaderView(date: Date())
            PlanningDayHeaderView(date: tomorrow)
        }
        .environment(MainViewState(selectedDate: tomorrow))
    }
    .esdsTheme(.calendar)
}
