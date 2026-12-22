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

struct DaySelectionStyleModifier<S: InsettableShape>: ViewModifier {
    @Environment(\.esdsTheme) private var theme

    let isToday: Bool
    let isSelected: Bool
    let shape: S
    var inset: CGFloat = 0
    var fillsContent = false
    var defaultBackground: Color?

    private var foregroundColor: Color {
        if isToday && isSelected {
            return theme.color.contentOnBrand
        } else if isToday || isSelected {
            return theme.color.contentBrand
        } else {
            return theme.color.contentPrimary
        }
    }

    func body(content: Content) -> some View {
        content
            .foregroundStyle(foregroundColor)
            .background {
                if fillsContent {
                    selectionShape.scaledToFill()
                } else {
                    selectionShape.padding(inset)
                }
            }
    }

    @ViewBuilder private var selectionShape: some View {
        if isSelected {
            shape.fill(isToday ? theme.color.backgroundBrand : theme.color.backgroundBrand.opacity(0.1))
        } else if isToday {
            shape.strokeBorder(theme.color.borderBrand)
        } else if let defaultBackground {
            shape.fill(defaultBackground)
        }
    }
}

extension View {
    func daySelectionStyle(isToday: Bool, isSelected: Bool) -> some View {
        modifier(DaySelectionStyleModifier(isToday: isToday, isSelected: isSelected, shape: Circle(), fillsContent: true))
    }

    func daySelectionStyle(isToday: Bool, isSelected: Bool, inset: CGFloat) -> some View {
        modifier(DaySelectionStyleModifier(isToday: isToday, isSelected: isSelected, shape: Circle(), inset: inset))
    }

    func daySelectionStyle(
        isToday: Bool,
        isSelected: Bool,
        in shape: some InsettableShape,
        defaultBackground: Color? = nil
    ) -> some View {
        modifier(DaySelectionStyleModifier(
            isToday: isToday,
            isSelected: isSelected,
            shape: shape,
            defaultBackground: defaultBackground
        ))
    }
}
