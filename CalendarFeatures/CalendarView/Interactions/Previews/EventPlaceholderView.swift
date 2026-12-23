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

struct EventDropHighlightView: View {
    @Environment(\.esdsTheme) private var theme

    var body: some View {
        theme.color.borderDatavizGrayDim1
            .opacity(0.1)
            .allowsHitTesting(false)
    }
}

struct EventPlaceholderView: View {
    static let transition = AnyTransition.opacity.combined(with: .scale(scale: 0.96))
    static let animation = Animation.snappy(duration: 0.2)

    let placeholder: EventPlaceholder

    var body: some View {
        Text(placeholder.title)
            .font(.caption.bold())
            .lineLimit(1)
            .frame(maxHeight: .infinity)
            .eventCellStyle(event: placeholder, cornerRadius: IKRadius.small)
            .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
    }
}

#Preview {
    VStack {
        EventPlaceholderView(placeholder: EventPlaceholder(moving: .preview, to: .now, calendar: .current))

        EventPlaceholderView(
            placeholder: EventPlaceholder(
                creationWithColors: .preview,
                isAllDay: true,
                start: .now,
                end: .now.addingTimeInterval(3600)
            )
        )
    }
    .frame(maxWidth: 200, maxHeight: 50)
    .padding()
}
