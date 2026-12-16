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
import CalendarResources
import DesignSystem
import ESDSFoundation
import InfomaniakCore
import InfomaniakCoreSwiftUI
import SwiftUI

public struct ParticipantCellView: View {
    @Environment(\.esdsTheme) private var theme

    let avatar: UIAvatarType?
    let displayName: String
    let email: String
    let avatarSize: CGFloat
    let isOrganizer: Bool
    let status: UIParticipationStatus?

    public init(
        avatar: UIAvatarType?,
        displayName: String,
        email: String,
        avatarSize: CGFloat = 40,
        isOrganizer: Bool,
        status: UIParticipationStatus?
    ) {
        self.avatar = avatar
        self.displayName = displayName
        self.email = email
        self.avatarSize = avatarSize
        self.isOrganizer = isOrganizer
        self.status = status
    }

    public init(attendee: UIAttendee, avatarSize: CGFloat = 40) {
        avatar = attendee.contact?.avatar
        self.avatarSize = avatarSize
        displayName = attendee.displayName ?? attendee.email
        email = attendee.email
        isOrganizer = attendee.isOrganizer
        status = attendee.status
    }

    public var body: some View {
        PersonCellView(
            avatar: avatar,
            displayName: displayName,
            email: email,
            avatarSize: avatarSize
        ) {
            if status != nil || isOrganizer {
                HStack(spacing: 0) {
                    if let status {
                        Text(status.name)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(status.color(theme: theme))
                    }

                    if isOrganizer {
                        Text(status == nil
                            ? CalendarResourcesStrings.sectionOrganizerHeader
                            : " • \(CalendarResourcesStrings.sectionOrganizerHeader)")
                            .font(.footnote)
                            .foregroundStyle(theme.color.contentPrimary)
                    }
                }
            }
        }
    }
}

public struct AccountCellView: View {
    let rawAvatarURL: String?
    let displayName: String
    let email: String
    let avatarSize: CGFloat

    public init(
        rawAvatarURL: String?,
        displayName: String,
        email: String,
        avatarSize: CGFloat = 40
    ) {
        self.rawAvatarURL = rawAvatarURL
        self.displayName = displayName
        self.email = email
        self.avatarSize = avatarSize
    }

    public var body: some View {
        PersonCellView<EmptyView>(
            avatar: .user(rawURL: rawAvatarURL),
            displayName: displayName,
            email: email,
            avatarSize: avatarSize
        )
    }
}

public extension AccountCellView {
    init(account: CalendarAccount) {
        self.init(
            rawAvatarURL: account.user.avatar,
            displayName: account.user.displayName,
            email: account.user.email
        )
    }
}

private struct PersonCellView<AdditionalContent: View>: View {
    @Environment(\.esdsTheme) private var theme

    let avatar: UIAvatarType?
    let displayName: String
    let email: String
    let avatarSize: CGFloat

    private let additionalContent: AdditionalContent?

    init(
        avatar: UIAvatarType?,
        displayName: String,
        email: String,
        avatarSize: CGFloat = 40,
        @ViewBuilder additionalContent: () -> AdditionalContent
    ) {
        self.avatar = avatar
        self.displayName = displayName
        self.email = email
        self.avatarSize = avatarSize
        self.additionalContent = additionalContent()
    }

    init(
        avatar: UIAvatarType?,
        displayName: String,
        email: String,
        avatarSize: CGFloat = 40
    ) {
        self.avatar = avatar
        self.displayName = displayName
        self.email = email
        self.avatarSize = avatarSize
        additionalContent = nil
    }

    var body: some View {
        HStack(spacing: 8) {
            AvatarView(avatar: avatar, displayName: displayName, email: email)
                .frame(width: avatarSize, height: avatarSize)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 0) {
                Text(displayName)
                    .foregroundStyle(theme.color.contentPrimary)

                if displayName != email {
                    Text(email)
                        .font(.subheadline)
                        .foregroundStyle(theme.color.contentSecondary)
                }

                if let additionalContent {
                    additionalContent
                }
            }
            .lineLimit(1)
        }
    }
}
