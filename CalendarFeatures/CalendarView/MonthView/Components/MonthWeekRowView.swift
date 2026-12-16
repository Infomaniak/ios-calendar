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

import DesignSystem
import ESDSFoundation
import SwiftUI

struct MonthWeekRowView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.esdsTheme) private var theme

    let days: [Date]
    let today: Date
    let layout: MonthWeekLayout?
    let metrics: MonthGridMetrics
    let rowHeight: CGFloat
    let bottomExtension: CGFloat
    let showWeekNumber: Bool
    let monthInterval: DateInterval

    private var inMonthColumns: Set<Int> {
        Set(days.indices.filter { isInMonth(days[$0]) })
    }

    private var laneCount: Int {
        metrics.maxEventsCount(rowHeight: rowHeight)
    }

    private var truncatedLaneCount: Int {
        min(metrics.maxEventsCountWithHiddenEventsIndicator(rowHeight: rowHeight), laneCount)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if showWeekNumber, let firstDay = days.first {
                Text(calendar.component(.weekOfYear, from: firstDay), format: .number)
                    .lineLimit(1)
                    .font(.caption2)
                    .foregroundStyle(theme.color.contentTertiary)
                    .frame(width: metrics.weekNumberWidth, height: metrics.totalDayNumberHeight)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .overlay(alignment: .trailing) {
                        separator
                            .frame(width: MonthGridMetrics.separatorThickness)
                    }
            }

            ZStack(alignment: .top) {
                HStack(spacing: 0) {
                    ForEach(days, id: \.self) { day in
                        MonthDayCellView(
                            day: day,
                            isInMonth: isInMonth(day),
                            isToday: calendar.isDate(day, inSameDayAs: today)
                        )
                        .overlay(alignment: .trailing) {
                            separator
                                .frame(width: MonthGridMetrics.separatorThickness)
                        }
                    }
                }
                .overlay(alignment: .top) {
                    separator
                        .frame(height: MonthGridMetrics.separatorThickness)
                }

                if let layout, laneCount > 0 {
                    MonthWeekEventsView(
                        segments: layout.visibleSegments(laneCount: laneCount, truncatedLaneCount: truncatedLaneCount),
                        inMonthColumns: inMonthColumns,
                        columnsWithHiddenEvents: layout.columnsWithHiddenEvents(
                            laneCount: laneCount,
                            truncatedLaneCount: truncatedLaneCount
                        ),
                        truncatedLaneCount: truncatedLaneCount,
                        laneHeight: metrics.laneHeight
                    )
                    .padding(.top, metrics.totalDayNumberHeight)
                }
            }
            .monthWeekInteractions(days: days, metrics: metrics)
        }
        .frame(height: rowHeight + bottomExtension)
    }

    private func isInMonth(_ day: Date) -> Bool {
        monthInterval.contains(day) && day < monthInterval.end
    }

    private var separator: some View {
        theme.color.borderDim2
            .allowsHitTesting(false)
    }
}
