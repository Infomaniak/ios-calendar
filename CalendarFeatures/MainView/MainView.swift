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
import CalendarEventDetailsView
import Contacts
@preconcurrency import InAppTwoFactorAuthentication
import InfomaniakDI
@preconcurrency import MultiplatformCalendar
import OSLog
import SwiftUI

private struct PresentedOccurrenceId: Identifiable {
    let id: String
}

public struct MainView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.calendarAccounts) private var calendarAccounts
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(MainViewState.self) private var mainViewState
    @Environment(UniversalLinksState.self) private var universalLinksState

    @State private var presentedOccurrenceId: PresentedOccurrenceId?

    public init() {}

    public var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                RegularMainView()
            } else {
                CompactMainView()
            }
        }
        .task(id: calendarAccounts) {
            syncAccountData()
            registerDevices()
            await checkTwoFactorAuthenticationChallenges()
            await askForPermissions()
        }
        .sceneLifecycle(willEnterForeground: willEnterForeground, didEnterBackground: didEnterBackground)
        .onAppear {
            if let pendingAction = universalLinksState.pendingAction {
                consume(pendingAction)
            }
        }
        .onChange(of: universalLinksState.pendingAction) { _, pendingAction in
            guard let pendingAction else { return }
            consume(pendingAction)
        }
        .sheet(item: $presentedOccurrenceId) { presentedOccurrenceId in
            OpenEventDetailsIntentView(occurrenceId: presentedOccurrenceId.id)
        }
    }

    private func consume(_ action: UniversalLinksState.UniversalLinkAction) {
        switch action {
        case .goTo(.event(let occurrenceId)):
            CalendarMatomoEvent.widget(.openEvent).track()
            mainViewState.presentedEvent = nil
            presentedOccurrenceId = PresentedOccurrenceId(id: occurrenceId)
        case .goTo(.newEvent):
            mainViewState.presentedEvent = nil
            presentedOccurrenceId = nil
            mainViewState.selectedDate = calendar.startOfDay(for: .now)
            mainViewState.isShowingEventCreation = true
        }
        universalLinksState.pendingAction = nil
    }

    private func willEnterForeground() {
        syncAccountData()

        Task {
            @InjectService var accountManager: CalendarCore.AccountManager
            await accountManager.updateAccounts()
            await checkTwoFactorAuthenticationChallenges()
            await askForPermissions()
        }
    }

    private func didEnterBackground() {
        Task {
            @InjectService var eventAlarmNotification: EventAlarmNotificationsService
            await eventAlarmNotification.scheduleNotificationsForEventAlarms()
        }
    }

    private func askForPermissions() async {
        guard !calendarAccounts.isEmpty else { return }

        if CNContactStore.authorizationStatus(for: .contacts) == .notDetermined {
            do {
                let contactsPermissionGranted = try await CNContactStore().requestAccess(for: .contacts)
                if contactsPermissionGranted {
                    syncAccountData()
                }
            } catch {
                Logger.general.error("Failed to request contacts permission: \(error.localizedDescription)")
            }
        }

        await NotificationsHelper.askForPermissions()
    }

    private func registerDevices() {
        Task {
            @InjectService var accountManager: CalendarCore.AccountManager
            await accountManager.registerDevicesIfNeeded()
        }
    }

    private func checkTwoFactorAuthenticationChallenges() async {
        @InjectService var accountManager: CalendarCore.AccountManager
        let sessions = await accountManager.inAppTwoFactorAuthenticationSessions()

        @InjectService var inAppTwoFactorAuthenticationManager: InAppTwoFactorAuthenticationManagerable
        inAppTwoFactorAuthenticationManager.checkConnectionAttempts(using: sessions)
    }

    private func syncAccountData() {
        Task {
            @InjectService var syncHelper: CalendarSyncHelper
            await syncHelper.sync()
        }
    }
}

#Preview {
    MainView()
        .environment(MainViewState())
        .environment(UniversalLinksState())
}
