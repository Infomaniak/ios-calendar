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
import SwiftUI

struct TimelinePlaceholderLayerView: View {
    @Environment(\.calendar) private var calendar

    @Environment(EventInteractionModel.self) private var interaction

    let date: Date
    let pointsPerHour: CGFloat

    private var day: DateInterval? {
        return calendar.dateInterval(of: .day, for: date)
    }

    private var placeholder: EventPlaceholder? {
        guard let placeholder = interaction.gridPlaceholder,
              !placeholder.isAllDay,
              let day,
              placeholder.start < day.end,
              placeholder.end > day.start
        else { return nil }

        return placeholder
    }

    var body: some View {
        ZStack(alignment: .top) {
            if let placeholder, let day {
                let start = max(placeholder.start, day.start)
                let end = min(placeholder.end, day.end)

                DayEventView(
                    placeholder: placeholder,
                    height: TimelineEventLayout.preferredHeight(
                        duration: max(end.timeIntervalSince(start), EventInteractionModel.snapInterval),
                        pointsPerHour: pointsPerHour
                    )
                )
                #if canImport(UIKit)
                .overlay {
                    if interaction.resizingEventId != nil {
                        RoundedRectangle(cornerRadius: IKRadius.medium)
                            .strokeBorder(placeholder.colors.sourceColor, lineWidth: 2)
                        EventResizeDotsView(showsStart: start == placeholder.start, showsEnd: end == placeholder.end) { _ in
                            EventResizeDotView(color: placeholder.colors.sourceColor)
                        }
                    }
                }
                #endif
                .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
                .offset(
                    y: CGFloat(start.timeIntervalSince(day.start) / 3600) * pointsPerHour + TimelineEventLayout.verticalSpacing
                )
                .transition(EventPlaceholderView.transition)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(EventPlaceholderView.animation, value: placeholder)
    }
}
