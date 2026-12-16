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

import Foundation
import InfomaniakDI
@preconcurrency import MultiplatformCalendar
import WidgetKit

public extension MultiplatformCalendar.AccountManager {
    func observeHiddenAccountIds() -> some AsyncSequence<Set<CalendarAccount.ID>, Never> {
        observeAccountsVisibilityByIdValue().map { visibilities in
            // The map is bridged with plain NSNumber keys and values, casting them to KotlinLong crashes
            var hiddenAccountIds = Set<CalendarAccount.ID>()
            for case (let accountId as NSNumber, let isVisible as NSNumber) in visibilities as NSDictionary
                where !isVisible.boolValue {
                hiddenAccountIds.insert(accountId.intValue)
            }
            return hiddenAccountIds
        }
    }

    func updateAccountVisibility(userId: CalendarAccount.ID, isVisible: Bool) async throws {
        try await updateAccountVisibility(accountId: Int64(userId), visible: isVisible)

        WidgetCenter.shared.reloadAllTimelines()

        if isVisible {
            @InjectService var calendarSyncHelper: CalendarSyncHelper
            await calendarSyncHelper.sync()
        }

        @InjectService var eventAlarmNotification: EventAlarmNotificationsService
        await eventAlarmNotification.scheduleNotificationsForEventAlarms()
    }
}
