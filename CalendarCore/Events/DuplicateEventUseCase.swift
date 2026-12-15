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

import InfomaniakDI
import MultiplatformCalendar
import WidgetKit

public struct DuplicateEventUseCase: Sendable {
    public init() {}

    public func execute(occurrenceId: String, calendarId: String? = nil) async throws {
        @InjectService var calendarSDK: CalendarCoreGraph
        @InjectService var accountManager: AccountManager

        let (occurrence, originalData) = try await calendarSDK.calendarManager
            .getOccurrenceAndEditData(occurrenceId: occurrenceId)

        var draft = EventDraft(event: occurrence, editData: originalData)
        draft.calendarId = calendarId ?? occurrence.calendarIdValue

        let calendar = await calendarSDK.calendarManager.observeCalendars()
            .first { _ in true }?
            .flatMap(\.calendars)
            .first { $0.idValue == draft.calendarId }

        if let calendar, let user = await accountManager.calendarAccounts[Int(calendar.accountIdValue)]?.user {
            draft.replaceOrganizer(with: Organizer(user: user))
        }

        let errors = EventDraftValidator().validate(draft)
        guard errors.isEmpty else {
            throw EventDraftValidator.ValidationErrors(errors: errors)
        }

        let meetRoom = try await calendarSDK.calendarManager.meetRoom(for: draft)
        try await calendarSDK.calendarManager.createEvent(
            data: draft.toEventEditData(preservingTiming: originalData.timing, meetRoom: meetRoom)
        )

        WidgetCenter.shared.reloadAllTimelines()
    }
}
