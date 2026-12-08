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
import CalendarResources
import DesignSystem
import ESDSFoundation
import SwiftUI

struct EventTitleRow: View {
    @Environment(\.esdsTheme) private var theme

    let title: AttributedString
    let eventColor: Color

    var body: some View {
        HStack(alignment: .iconAndMultilineTextAlignment) {
            Circle()
                .fill(eventColor)
                .frame(width: IKIconSize.medium.rawValue, height: IKIconSize.medium.rawValue)
                .verticalAlignmentGuideForIcon()

            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(theme.color.contentPrimary)
                .verticalAlignmentGuideForMultilineText()
        }
    }
}

#Preview {
    EventTitleRow(
        title: UIEventDetails.preview.displayTitle,
        eventColor: .green
    )
}
