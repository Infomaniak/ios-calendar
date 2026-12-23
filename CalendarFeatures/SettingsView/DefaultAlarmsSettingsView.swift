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
import OSLog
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
    @State private var eventAlarms: [DefaultAlarm]?
    @State private var allDayEventAlarms: [DefaultAlarm]?
    @State private var saveAlarmsTask: Task<Void, Never>?
    @State private var saveError: CalendarError?

    let account: CalendarAccount
    let isShowingAccountHeader: Bool

    var body: some View {
        Form {
            if isShowingAccountHeader {
                Section {
                    AccountCellView(account: account)
                }
            }

            if let eventAlarms, let allDayEventAlarms {
                Section {
                    EditableAlarmsView(
                        alarms: Binding(get: { eventAlarms }, set: { saveAlarms($0, isAllDay: false) }),
                        isAllDay: false
                    )
                } header: {
                    Text(CalendarResourcesStrings.generalSettingsEventLabel)
                }

                Section {
                    EditableAlarmsView(
                        alarms: Binding(get: { allDayEventAlarms }, set: { saveAlarms($0, isAllDay: true) }),
                        isAllDay: true
                    )
                } header: {
                    Text(CalendarResourcesStrings.generalSettingsAllDayEventLabel)
                }
            }
        }
        .task {
            await observeAlarms(isAllDay: false)
        }
        .task {
            await observeAlarms(isAllDay: true)
        }
        .alert(error: $saveError) {}
        .navigationTitle(CalendarResourcesStrings.generalSettingsDefaultRemindersLabel)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func observeAlarms(isAllDay: Bool) async {
        for await alarms in DefaultAlarmsStore().observeAlarms(accountId: account.id, isAllDay: isAllDay) {
            setAlarms(alarms, isAllDay: isAllDay)
        }
    }

    private func saveAlarms(_ newAlarms: [DefaultAlarm], isAllDay: Bool) {
        let previousAlarms = isAllDay ? allDayEventAlarms : eventAlarms
        setAlarms(newAlarms, isAllDay: isAllDay)

        saveAlarmsTask = Task { [previousTask = saveAlarmsTask] in
            await previousTask?.value
            do {
                try await DefaultAlarmsStore().setAlarms(newAlarms, accountId: account.id, isAllDay: isAllDay)
            } catch {
                Logger.general.error("Failed to save default reminders: \(error.localizedDescription)")
                if (isAllDay ? allDayEventAlarms : eventAlarms) == newAlarms {
                    setAlarms(previousAlarms, isAllDay: isAllDay)
                }
                saveError = (error as? CalendarError) ?? .unknown
            }
        }
    }

    private func setAlarms(_ alarms: [DefaultAlarm]?, isAllDay: Bool) {
        if isAllDay {
            allDayEventAlarms = alarms
        } else {
            eventAlarms = alarms
        }
    }
}
