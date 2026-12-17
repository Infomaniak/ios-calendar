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

import ESDSFoundation
import SwiftUI

struct DaySpanBackgroundView: View {
    private nonisolated static let columnCount = 7

    @Environment(\.esdsTheme) private var theme

    let rowColumns: [ClosedRange<Int>?]

    var body: some View {
        GeometryReader { proxy in
            let spacing = DayCellView.horizontalSpacing
            let columnCount = CGFloat(Self.columnCount)
            let columnWidth = (proxy.size.width - spacing * (columnCount - 1)) / columnCount
            let rowHeight = DayCellView.maxHeight
            let diameter = max(min(columnWidth, rowHeight) - DayCellView.selectionInset * 2, 0)

            ForEach(rowColumns.indices, id: \.self) { row in
                if let columns = rowColumns[row] {
                    let startCenter = CGFloat(columns.lowerBound) * (columnWidth + spacing) + columnWidth / 2
                    let endCenter = CGFloat(columns.upperBound) * (columnWidth + spacing) + columnWidth / 2

                    Capsule()
                        .fill(theme.color.backgroundElevationSunken)
                        .frame(width: endCenter - startCenter + diameter, height: diameter)
                        .position(x: (startCenter + endCenter) / 2, y: CGFloat(row) * rowHeight + rowHeight / 2)
                        .transition(.opacity)
                }
            }
        }
        .animation(.default.speed(2.5), value: rowColumns)
        .accessibilityHidden(true)
    }

    nonisolated static func rowColumns(
        gridStart: Date,
        rowCount: Int,
        interval: DateInterval?,
        calendar: Foundation.Calendar
    ) -> [ClosedRange<Int>?] {
        guard let interval else {
            return Array(repeating: nil, count: rowCount)
        }

        let spanStart = calendar.startOfDay(for: interval.start)
        let spanEnd = calendar.startOfDay(for: interval.end)

        return (0 ..< rowCount).map { row in
            let columns = (0 ..< columnCount).filter { column in
                guard let date = calendar.date(byAdding: .day, value: row * columnCount + column, to: gridStart) else {
                    return false
                }

                let day = calendar.startOfDay(for: date)
                return spanStart <= day && day < spanEnd
            }

            guard let first = columns.first, let last = columns.last else { return nil }
            return first ... last
        }
    }
}
