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
import SwiftUI

extension View {
    func allDayInteractions(day: Date, placeholderHeight: CGFloat) -> some View {
        modifier(AllDayInteractionsModifier(day: day, placeholderHeight: placeholderHeight))
    }
}

private struct AllDayInteractionsModifier: ViewModifier {
    @Environment(\.calendar) private var calendar

    @Environment(EventInteractionModel.self) private var interaction

    let day: Date
    let placeholderHeight: CGFloat

    private var placeholder: EventPlaceholder? {
        guard let placeholder = interaction.placeholder,
              placeholder.isAllDay,
              placeholder.overlaps(day: day, calendar: calendar)
        else { return nil }

        return placeholder
    }

    func body(content: Content) -> some View {
        content
            .contentShape(.rect)
        #if canImport(UIKit)
            .eventDragMetrics { width in
                EventDragMetrics(compactSize: CGSize(width: width, height: placeholderHeight))
            }
        #endif
            .overlay(alignment: .top) {
                ZStack(alignment: .top) {
                    if let placeholder {
                        EventDropHighlightView()
                        if interaction.gridPlaceholder != nil {
                            EventPlaceholderView(placeholder: placeholder)
                                .frame(height: placeholderHeight)
                                .transition(EventPlaceholderView.transition)
                        }
                    }
                }
                .animation(EventPlaceholderView.animation, value: placeholder)
                .allowsHitTesting(false)
            }
            .onDrop(
                of: [.infomaniakCalendarEvent],
                delegate: AllDayDropDelegate(interaction: interaction, calendar: calendar, day: day)
            )
    }
}

private struct AllDayDropDelegate: EventDropDelegate {
    let interaction: EventInteractionModel
    let calendar: Foundation.Calendar
    let day: Date

    func hover(info: DropInfo) -> Bool {
        return interaction.hover(day: day, proposedStart: day, area: .allDayBar, calendar: calendar)
    }
}
