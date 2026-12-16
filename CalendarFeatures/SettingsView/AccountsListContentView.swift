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
import CalendarOnboardingView
import CalendarResources
import DesignSystem
import InfomaniakCoreCommonUI
import InfomaniakDI
import SwiftUI

public struct AccountsListContentView: View {
    @Environment(\.calendarAccounts) private var calendarAccounts

    @State private var isShowingNewAccountView = false

    private var sortedCalendarAccounts: [CalendarAccount] {
        return calendarAccounts.values
            .sorted { $0.user.displayName < $1.user.displayName }
    }

    public init() {}

    public var body: some View {
        List {
            ForEach(sortedCalendarAccounts) { account in
                Section {
                    NavigationLink {
                        AccountSettingsView(user: account.user)
                    } label: {
                        AccountCellView(account: account)
                    }
                }
                .listSectionSpacing(.compact)
            }

            Section {
                Button(CalendarResourcesStrings.buttonAddAccount) {
                    isShowingNewAccountView = true
                }
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .fullScreenCover(isPresented: $isShowingNewAccountView, onDismiss: {
            @InjectService var orientationManager: OrientationManageable
            orientationManager.setOrientationLock(.all)
        }, content: {
            SingleOnboardingView()
        })
        .navigationTitle(CalendarResourcesStrings.accountsTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    AccountsListContentView()
}
