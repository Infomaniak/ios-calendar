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
import InfomaniakDI
@preconcurrency import MultiplatformCalendar
import SwiftUI

struct DefaultAlarmsSettingsView: View {
    @Environment(\.calendarAccounts) private var calendarAccounts

    @State private var hiddenAccountIds = Set<CalendarAccount.ID>()

    private var accounts: [CalendarAccount] {
        calendarAccounts.values
            .filter { !hiddenAccountIds.contains($0.id) }
            .sorted { $0.user.displayName < $1.user.displayName }
    }

    var body: some View {
        ZStack {
            if accounts.count == 1, let account = accounts.first {
                AccountDefaultAlarmsView(account: account, isShowingAccountHeader: false)
            } else {
                List {
                    ForEach(accounts) { account in
                        Section {
                            NavigationLink {
                                AccountDefaultAlarmsView(account: account, isShowingAccountHeader: true)
                            } label: {
                                AccountCellView(account: account)
                            }
                        }
                    }
                }
                .listSectionSpacing(.compact)
                .navigationTitle(CalendarResourcesStrings.generalSettingsDefaultRemindersLabel)
                .navigationBarTitleDisplayMode(.inline)
            }
        }
        .task {
            await observeAccountsVisibility()
        }
    }

    private func observeAccountsVisibility() async {
        @InjectService var calendarSDK: CalendarCoreGraph
        for await hiddenAccountIds in calendarSDK.accountManager.observeHiddenAccountIds() {
            self.hiddenAccountIds = hiddenAccountIds
        }
    }
}

struct AccountDefaultAlarmsView: View {
    @State private var defaultAlarms: DefaultAlarms?

    let account: CalendarAccount
    let isShowingAccountHeader: Bool

    var body: some View {
        Form {
            if isShowingAccountHeader {
                Section {
                    AccountCellView(account: account)
                }
            }

            if defaultAlarms != nil {
                Section {
                    EditableAlarmsView(alarms: alarmsBinding(for: \.eventAlarms), isAllDay: false)
                } header: {
                    Text(CalendarResourcesStrings.generalSettingsEventLabel)
                }

                Section {
                    EditableAlarmsView(alarms: alarmsBinding(for: \.allDayEventAlarms), isAllDay: true)
                } header: {
                    Text(CalendarResourcesStrings.generalSettingsAllDayEventLabel)
                }
            }
        }
        .task {
            await loadDefaultAlarms()
        }
        .task(id: defaultAlarms) {
            await saveDefaultAlarms()
        }
        .navigationTitle(CalendarResourcesStrings.generalSettingsDefaultRemindersLabel)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func alarmsBinding(for keyPath: WritableKeyPath<DefaultAlarms, [EventAlarmDraft]>) -> Binding<[EventAlarmDraft]> {
        Binding(
            get: { defaultAlarms?[keyPath: keyPath] ?? [] },
            set: { defaultAlarms?[keyPath: keyPath] = $0 }
        )
    }

    private func loadDefaultAlarms() async {
        defaultAlarms = await TemporaryDefaultAlarmsManager().defaultAlarms(accountId: account.id)
    }

    private func saveDefaultAlarms() async {
        guard let defaultAlarms else { return }
        await TemporaryDefaultAlarmsManager().setDefaultAlarms(defaultAlarms, accountId: account.id)
    }
}
