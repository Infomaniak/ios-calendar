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
    @Environment(\.esdsTheme) private var theme

    let rowColumns: [ClosedRange<Int>?]

    var body: some View {
        GeometryReader { proxy in
            let spacing = DayCellView.horizontalSpacing
            let columnCount = CGFloat(DaySpan.columnCount)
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
}

struct DaySpan {
    static let columnCount = 7

    private let start: Date?
    private let end: Date?
    private let calendar: Foundation.Calendar

    init(interval: DateInterval?, calendar: Foundation.Calendar) {
        self.calendar = calendar
        if let interval {
            start = calendar.startOfDay(for: interval.start)
            end = calendar.startOfDay(for: interval.end)
        } else {
            start = nil
            end = nil
        }
    }

    func contains(_ date: Date) -> Bool {
        guard let start, let end else { return false }

        let day = calendar.startOfDay(for: date)
        return start <= day && day < end
    }

    func rowColumns(gridStart: Date, rowCount: Int) -> [ClosedRange<Int>?] {
        guard start != nil else {
            return Array(repeating: nil, count: rowCount)
        }

        return (0 ..< rowCount).map { row in
            let columns = (0 ..< Self.columnCount).filter { column in
                guard let date = calendar.date(byAdding: .day, value: row * Self.columnCount + column, to: gridStart) else {
                    return false
                }
                return contains(date)
            }

            guard let first = columns.first, let last = columns.last else { return nil }
            return first ... last
        }
    }
}
