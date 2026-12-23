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
import ESDSFoundation
import SwiftUI

struct TimelineBackgroundView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.esdsTheme) private var theme

    let date: Date
    let pointsPerHour: CGFloat
    let leadingOffset: CGFloat
    let verticalOffset: CGFloat

    enum Constants {
        static let labelFont = Font.caption2.weight(.semibold)
        static let labelFontSize = UIFont.scaledFontSize(.caption2, size: 11)
        static let labelSpacing: CGFloat = IKPadding.small

        static let weekSpacing: CGFloat = IKPadding.small + IKPadding.mini

        static let dateFormater: Date.FormatStyle = .dateTime.hour().minute()

        static let indexHeight: CGFloat = 0.5

        static let verticalInset = labelFontSize / 2

        static let leadingInset: CGFloat = {
            let font = UIFont.systemFont(
                ofSize: labelFontSize,
                weight: .semibold
            )

            let fakeDate = Calendar.current.date(from: DateComponents(hour: 12, minute: 0)) ?? .now
            let labelWidth = fakeDate.formatted(dateFormater)
                .size(withAttributes: [.font: font]).width + 2 * IKPadding.mini

            return labelWidth.rounded(.up) + labelSpacing
        }()
    }

    private var hourMarks: [Date] {
        let startOfDay = calendar.startOfDay(for: date)
        guard let startOfNextDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) else {
            return []
        }

        var marks = [Date]()
        var currentMark = startOfDay
        while currentMark < startOfNextDay {
            marks.append(currentMark)
            guard let nextMark = calendar.date(byAdding: .hour, value: 1, to: currentMark) else { break }
            currentMark = nextMark
        }

        marks.append(startOfNextDay)

        return marks
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(hourMarks.enumerated()), id: \.element) { index, mark in
                HStack(spacing: Constants.labelSpacing) {
                    Text(mark, format: Constants.dateFormater)
                        .font(Constants.labelFont)
                        .foregroundStyle(theme.color.contentSecondary)
                        .frame(width: leadingOffset - Constants.labelSpacing)

                    Rectangle()
                        .fill(theme.color.borderDim2)
                        .frame(height: Constants.indexHeight)
                        .offset(y: -Constants.indexHeight / 2)
                }
                .frame(height: verticalOffset * 2)
                .offset(y: CGFloat(index) * pointsPerHour)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .accessibilityHidden(true)
    }
}

#Preview {
    TimelineBackgroundView(
        date: .now,
        pointsPerHour: 50,
        leadingOffset: TimelineBackgroundView.Constants.leadingInset,
        verticalOffset: TimelineBackgroundView.Constants.verticalInset
    )
}
