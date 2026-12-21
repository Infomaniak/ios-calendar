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
import CalendarSettingsView
import DesignSystem
import ESDSFoundation
import ESDSSymbols
import InfomaniakCore
import InfomaniakDI
import MultiplatformCalendar
import SwiftUI

public struct CalendarListView: View {
    @Environment(\.esdsTheme) private var theme
    @Environment(\.calendarAccounts) private var calendarAccounts

    @State private var sectionsByAccount = [Int: [UICalendarSection]]()
    @State private var hiddenAccountIds = Set<CalendarAccount.ID>()

    let isCompact: Bool

    public init(isCompact: Bool) {
        self.isCompact = isCompact
    }

    public var body: some View {
        List {
            CalendarListContentView(sectionsByAccount: sectionsByAccount, hiddenAccountIds: hiddenAccountIds)

            Section {
                AdaptativeNavigationLink(isCompact: isCompact) {
                    AccountsListContentView()
                } label: {
                    Label {
                        Text(CalendarResourcesStrings.accountsTitle)
                            .foregroundStyle(theme.color.contentPrimary)
                    } icon: {
                        ESDSSymbols.circleUser.image
                    }
                }

                AdaptativeNavigationLink(isCompact: isCompact) {
                    SettingsView()
                } label: {
                    Label {
                        Text(CalendarResourcesStrings.settingsTitle)
                    } icon: {
                        ESDSSymbols.cog.image
                    }
                }
            } header: {
                Text(CalendarResourcesStrings.configurationMenuSectionTitle)
            } footer: {
                Text(CorePlatform.appVersionLabel(fallbackAppName: "Calendar"))
            }
        }
        .task(id: calendarAccounts) {
            await observeCalendars()
        }
        .task {
            await observeHiddenAccountIds()
        }
        .onAppear {
            CalendarMatomoEvent.calendarList(.open).track()
        }
        .listSectionSpacing(.compact)
    }

    private func observeCalendars() async {
        @InjectService var calendarSDK: CalendarCoreGraph
        for await sections in calendarSDK.calendarManager.observeCalendars() {
            sectionsByAccount = Dictionary(grouping: sections.map { UICalendarSection(section: $0) }, by: \.accountId)
        }
    }

    private func observeHiddenAccountIds() async {
        @InjectService var calendarSDK: CalendarCoreGraph
        for await hiddenAccountIds in calendarSDK.accountManager.observeHiddenAccountIds() {
            self.hiddenAccountIds = hiddenAccountIds
        }
    }
}
