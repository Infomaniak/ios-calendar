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
import CalendarResources
import DesignSystem
import ESDSFoundation
import SwiftUI

struct MultipleDaysHeaderView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.esdsTheme) private var theme

    @AppStorage(UserDefaults.shared.key(.showWeekNumbers), store: .shared)
    private var showWeekNumbers = DefaultPreferences.showWeekNumbers

    let layout: MultipleDaysLayout
    let date: Date
    let pagerScrollSync: CalendarPeriodPagerScrollSync

    var body: some View {
        HStack(spacing: 0) {
            ZStack {
                if showWeekNumbers {
                    Text(CalendarResourcesStrings.weekHeaderWeekNumber(calendar.component(.weekOfYear, from: date)))
                        .font(.caption2)
                        .foregroundStyle(theme.color.contentTertiary)
                        .padding(.trailing, TimelineBackgroundView.Constants.weekSpacing)
                }
            }
            .frame(width: TimelineBackgroundView.Constants.leadingInset, alignment: .trailing)

            TimelineView(.everyDay(calendar)) { timeline in
                CalendarPeriodPagerMirror(
                    scrollSync: pagerScrollSync,
                    viewCount: layout.pagerViewCount,
                    revealsNeighborsInSafeArea: layout.revealsNeighborsInSafeArea
                ) { pagerDate in
                    HStack(spacing: 0) {
                        ForEach(layout.pageDates(for: pagerDate, calendar: calendar), id: \.self) { day in
                            LargeDayHeaderView(date: day, isToday: calendar.isDate(day, inSameDayAs: timeline.date))
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.leading, value: .medium)
    }
}
