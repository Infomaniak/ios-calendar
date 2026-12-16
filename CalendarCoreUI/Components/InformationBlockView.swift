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
import ESDSFoundation
import ESDSSymbols
import SwiftUI

public extension InformationBlockView {
    enum State: Sendable {
        case info

        var symbol: ESDSSymbols {
            switch self {
            case .info:
                return .circleInfo
            }
        }

        func backgroundColor(theme: ESDSTheme) -> Color {
            switch self {
            case .info:
                return theme.color.backgroundFeedbackInformationDim3
            }
        }

        func borderColor(theme: ESDSTheme) -> Color {
            switch self {
            case .info:
                return theme.color.borderFeedbackInformationDim1
            }
        }

        func contentColor(theme: ESDSTheme) -> Color {
            switch self {
            case .info:
                return theme.color.contentOnFeedbackInformationDim3
            }
        }
    }
}

public struct InformationBlockAction {
    let title: String
    let action: () -> Void

    public init(title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }
}

public struct InformationBlockView: View {
    @Environment(\.esdsTheme) private var theme

    let state: State
    let text: String
    let action: InformationBlockAction?

    public init(state: State, text: String, action: InformationBlockAction? = nil) {
        self.state = state
        self.text = text
        self.action = action
    }

    public var body: some View {
        VStack(spacing: IKPadding.small) {
            HStack(alignment: action == nil ? .center : .top, spacing: IKPadding.medium) {
                state.symbol.image
                    .font(.system(size: IKIconSize.large.rawValue))
                    .accessibilityHidden(true)

                Text(text)
                    .font(.body)
                    .multilineTextAlignment(.leading)
            }
            .foregroundStyle(state.contentColor(theme: theme))

            if let action {
                Button(action: action.action) {
                    Text(action.title)
                        .font(.body.weight(.emphasized))
                        .foregroundStyle(theme.color.contentPrimary)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
        }
        .padding(value: .medium)
        .background(state.backgroundColor(theme: theme), in: theme.radius.threeXl)
        .overlay {
            theme.radius.threeXl
                .strokeBorder(state.borderColor(theme: theme), lineWidth: 1)
        }
    }
}

#Preview {
    VStack {
        InformationBlockView(
            state: .info,
            text: "The limit is 100 guests."
        )

        InformationBlockView(
            state: .info,
            text: "Allow notifications in your device settings.",
            action: InformationBlockAction(title: "Open system settings") {}
        )
    }
    .padding()
}
