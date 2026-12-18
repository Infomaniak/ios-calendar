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
import ESDSFoundation
import SwiftUI

struct LargeDayHeaderView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.esdsTheme) private var theme
    @Environment(MainViewState.self) private var mainViewState

    let date: Date
    let isToday: Bool

    private var isSelected: Bool {
        calendar.isDate(date, inSameDayAs: mainViewState.selectedDate)
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(date, format: .dateTime.weekday(.abbreviated))
                .textCase(.uppercase)
                .font(.caption)
                .foregroundStyle(isToday ? theme.color.contentBrand : theme.color.contentPrimary)

            Text(date, format: .dateTime.day())
                .font(.body.weight(.semibold))
                .padding(value: .micro)
                .frame(maxWidth: .infinity)
                .frame(height: DayCellView.maxHeight)
                .daySelectionStyle(isToday: isToday, isSelected: isSelected, inset: IKPadding.mini)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(date, format: .dateTime.weekday(.wide).day().month(.wide)))
        .accessibilityAddTraits(.isHeader)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    let tomorrow = Date.now.addingTimeInterval(86400)
    VStack {
        HStack {
            LargeDayHeaderView(date: .now, isToday: true)
            LargeDayHeaderView(date: tomorrow, isToday: false)
        }
        .environment(MainViewState())
        HStack {
            LargeDayHeaderView(date: .now, isToday: true)
            LargeDayHeaderView(date: tomorrow, isToday: false)
        }
        .environment(MainViewState(selectedDate: tomorrow))
    }
    .esdsTheme(.calendar)
}
