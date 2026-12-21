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

import CalendarCore
import CalendarCoreUI
import CalendarResources
import DesignSystem
import ESDSFoundation
import ESDSSymbols
import InfomaniakCoreSwiftUI
import SwiftUI

struct OpenLinkRow: View {
    @Environment(\.esdsTheme) private var theme

    let title: String
    let buttonTitle: String
    let icon: ESDSSymbols
    let linkURL: URL
    let showLink: Bool

    var body: some View {
        HStack(spacing: theme.spacing.xl) {
            Label {
                VStack(alignment: .leading) {
                    Text(title)

                    if showLink {
                        Text("\(linkURL.absoluteString)")
                            .lineLimit(1)
                            .font(.footnote)
                            .foregroundStyle(theme.color.contentSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } icon: {
                icon.image
            }
            .labelStyle(.formLabel)

            Link(destination: linkURL) {
                Text(buttonTitle)
                    .foregroundStyle(theme.color.backgroundBrand)
                    .font(.body.weight(.emphasized))
                    .padding(.horizontal, theme.spacing.lg)
                    .padding(.vertical, theme.spacing.sm)
                    .background(theme.color.backgroundBrand.opacity(0.1), in: .capsule)
            }
            .buttonStyle(.plain)
            .environment(\.openURL, OpenURLAction { _ in
                Matomo.EventDetails.openLink.track()
                return .systemAction
            })

            ShareLink(item: linkURL) {
                ESDSSymbols.squareArrowOutUpRight.image
                    .font(.system(size: IKIconSize.large.rawValue))
            }
            .accessibilityLabel(CalendarResourcesStrings.shareLabel)
        }
    }
}
