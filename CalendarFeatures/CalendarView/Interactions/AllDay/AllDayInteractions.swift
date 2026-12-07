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

extension View {
    func allDayInteractions(day: Date, placeholderHeight: CGFloat) -> some View {
        modifier(AllDayInteractionsModifier(day: day, placeholderHeight: placeholderHeight))
    }
}

private struct AllDayInteractionsModifier: ViewModifier {
    @Environment(\.calendar) private var calendar
    @Environment(\.esdsTheme) private var theme

    @Environment(EventInteractionModel.self) private var interaction

    let day: Date
    let placeholderHeight: CGFloat

    private var placeholder: EventPlaceholder? {
        guard let placeholder = interaction.placeholder,
              placeholder.isAllDay,
              calendar.isDate(placeholder.start, inSameDayAs: day)
        else { return nil }

        return placeholder
    }

    func body(content: Content) -> some View {
        content
            .contentShape(.rect)
            .overlay(alignment: .top) {
                ZStack(alignment: .top) {
                    if let placeholder {
                        theme.color.borderDatavizGrayDim1
                            .opacity(0.1)

                        EventPlaceholderView(placeholder: placeholder, style: .compact)
                            .frame(height: placeholderHeight)
                            .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    }
                }
                .animation(.snappy(duration: 0.2), value: placeholder)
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

    func dropEntered(info: DropInfo) {
        _ = hover()
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        return DropProposal(operation: hover() ? .move : .forbidden)
    }

    func dropExited(info: DropInfo) {
        interaction.hoverExited()
    }

    func performDrop(info: DropInfo) -> Bool {
        interaction.drop(calendar: calendar)
        return true
    }

    private func hover() -> Bool {
        return interaction.hover(day: day, proposedStart: day, area: .allDayBar, calendar: calendar)
    }
}
