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
import InfomaniakCore
import InfomaniakCoreSwiftUI
import InfomaniakDI
import InfomaniakLogin
@preconcurrency import MultiplatformCalendar
import OSLog
import SwiftUI

public struct AccountSettingsView: View {
    @Environment(\.esdsTheme) private var theme
    @Environment(\.dismiss) private var dismiss

    @InjectService private var accountManager: CalendarCore.AccountManager
    @InjectService private var tokenStore: TokenStore
    @InjectService private var calendarSDK: CalendarCoreGraph

    @State private var isShowingLogOutAlert = false

    @State private var isVisible: Bool?

    @State private var delegate: AccountSettingsViewDelegate
    @State private var presentedAccountDeletionToken: ApiToken?

    private let user: UserProfile
    private let iconSize: CGFloat = 48

    private var isVisibleBinding: Binding<Bool> {
        Binding {
            isVisible ?? true
        } set: { newValue in
            updateVisibility(newValue)
        }
    }

    public init(user: UserProfile) {
        self.user = user
        _delegate = State(wrappedValue: AccountSettingsViewDelegate(userId: user.id))
    }

    public var body: some View {
        List {
            Section {
                Toggle(CalendarResourcesStrings.showAccountToggle, isOn: isVisibleBinding)
                    .foregroundStyle(theme.color.contentPrimary)
                    .disabled(isVisible == nil)

                Button {
                    presentedAccountDeletionToken = tokenStore.tokenFor(userId: user.id)?.apiToken
                } label: {
                    HStack {
                        Text(CalendarResourcesStrings.buttonDeleteAccount)
                            .foregroundStyle(theme.color.contentPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        ESDSSymbols.squareArrowOutUpRight.image
                            .foregroundStyle(theme.color.contentBrand)
                            .font(.system(size: 24))
                            .accessibilityHidden(true)
                    }
                }
                .sheet(item: $presentedAccountDeletionToken) { userToken in
                    DeleteAccountView(token: userToken, delegate: delegate)
                }
            } header: {
                HStack(spacing: IKPadding.medium) {
                    AvatarView(
                        avatar: .user(rawURL: user.avatar),
                        displayName: user.displayName,
                        email: user.email
                    )
                    .frame(width: iconSize, height: iconSize)

                    VStack(alignment: .leading, spacing: 0) {
                        Text(user.displayName)
                            .font(.title3)
                            .foregroundStyle(theme.color.contentPrimary)
                        Text(user.email)
                            .font(.callout)
                            .foregroundStyle(theme.color.contentSecondary)
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, value: .small)
            }

            Button(CalendarResourcesStrings.buttonLogOut, role: .destructive) {
                isShowingLogOutAlert = true
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .logoutAlert(isPresented: $isShowingLogOutAlert, email: user.email, message: nil) {
                await accountManager.removeAccountFor(userId: user.id)
                Matomo.Account.remove.track()
                dismiss()
            }
        }
        .navigationTitle(user.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await observeVisibility()
        }
    }

    private func observeVisibility() async {
        for await hiddenAccountIds in calendarSDK.accountManager.observeHiddenAccountIds() {
            isVisible = !hiddenAccountIds.contains(user.id)
        }
    }

    private func updateVisibility(_ newValue: Bool) {
        let previousValue = isVisible
        isVisible = newValue

        Task {
            do {
                try await calendarSDK.accountManager.updateAccountVisibility(userId: user.id, isVisible: newValue)
            } catch {
                Logger.general.error("Failed to update account visibility: \(error.localizedDescription)")
                isVisible = previousValue
            }
        }
    }
}

struct DeleteAccountView: UIViewControllerRepresentable {
    let token: ApiToken
    let delegate: DeleteAccountDelegate

    func makeUIViewController(context: Context) -> UINavigationController {
        return DeleteAccountViewController.instantiateInViewController(
            delegate: delegate,
            accessToken: token.accessToken,
            navBarColor: nil,
            navBarButtonColor: nil
        )
    }

    func updateUIViewController(_ uiViewController: UINavigationController, context: Context) {
        // Not needed
    }
}

extension ApiToken: @retroactive Identifiable {
    public var id: String {
        return "\(userId)\(accessToken)"
    }
}

@MainActor
final class AccountSettingsViewDelegate: DeleteAccountDelegate {
    @LazyInjectService private var accountManager: CalendarCore.AccountManager

    let userId: Int

    init(userId: Int) {
        self.userId = userId
    }

    nonisolated func didCompleteDeleteAccount() {
        Task {
            await accountManager.removeAccountFor(userId: userId)
        }
    }

    nonisolated func didFailDeleteAccount(error: InfomaniakLoginError) {
        Logger.general.error("Error during deletion: \(error)")
    }
}
