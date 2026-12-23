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
import ESDSFoundation
import SwiftUI

struct MultipleDaysColumnView: View {
    enum Constants {
        static let eventsSpacing: CGFloat = 2
    }

    struct Separator: View {
        @Environment(\.esdsTheme) private var theme

        var body: some View {
            Rectangle()
                .fill(theme.color.borderDim2)
                .frame(width: TimelineBackgroundView.Constants.indexHeight)
                .frame(maxHeight: .infinity)
        }
    }

    @Environment(\.calendar) private var calendar
    @Environment(EventInteractionModel.self) private var interaction

    let date: Date
    let layout: TimelineEventLayout?
    let pointsPerHour: CGFloat
    let hPadding: CGFloat

    private var isDropTarget: Bool {
        #if canImport(UIKit)
        if interaction.creationPreview != nil, let placeholder = interaction.placeholder, !placeholder.isAllDay {
            return calendar.isDate(placeholder.start, inSameDayAs: date)
        }
        #endif
        return interaction.timelineDropDay == date
    }

    var body: some View {
        TimelineEventsView(layout: layout, pointsPerHour: pointsPerHour, spacing: Constants.eventsSpacing, indent: hPadding)
            .timelineInteractions(date: date, pointsPerHour: pointsPerHour)
            .padding(.horizontal, Constants.eventsSpacing)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                if isDropTarget {
                    EventDropHighlightView()
                }
            }
            .overlay(alignment: .trailing) {
                Separator()
            }
    }
}

#Preview {
    MultipleDaysColumnView(
        date: .now,
        layout: Calendar.current.dateInterval(of: .day, for: .now).map {
            TimelineEventLayout(events: [.preview, .shortPreview], day: $0)
        },
        pointsPerHour: 64,
        hPadding: 8
    )
    .environment(MainViewState())
    .environment(EventInteractionModel())
}
