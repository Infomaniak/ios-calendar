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
@preconcurrency import InAppTwoFactorAuthentication
import InfomaniakDI
import UserNotifications

@MainActor
final class NotificationCenterDelegate: NSObject, @preconcurrency UNUserNotificationCenterDelegate {
    private func handleTwoFactorAuthenticationNotification(_ notification: UNNotification) {
        @InjectService var inAppTwoFactorAuthenticationManager: InAppTwoFactorAuthenticationManagerable
        guard let userId = inAppTwoFactorAuthenticationManager.handleRemoteNotification(notification) else { return }

        Task {
            @InjectService var accountManager: AccountManager
            guard let session = await accountManager.inAppTwoFactorAuthenticationSession(for: userId) else {
                return
            }
            inAppTwoFactorAuthenticationManager.checkConnectionAttempts(using: session)
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        handleTwoFactorAuthenticationNotification(notification)
        return []
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        handleTwoFactorAuthenticationNotification(response.notification)
    }
}
