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

public struct CreateEventUseCase: Sendable {
    public init() {}

    @discardableResult
    public func execute(draft: EventDraft) async throws -> OccurrenceId {
        try await execute(draft: draft, preserving: nil)
    }

    @discardableResult
    func execute(draft: EventDraft, preserving originalData: EventEditData?) async throws -> OccurrenceId {
        let errors = try await EventDraftValidator().validate(draft)
        guard errors.isEmpty else {
            throw EventDraftValidator.ValidationErrors(errors: errors)
        }

        @InjectService var calendarSDK: CalendarCoreGraph
        let meetRoom = try await calendarSDK.calendarManager.meetRoom(for: draft)
        let occurrenceId = try await calendarSDK.calendarManager.createEvent(
            data: draft.toEventEditData(preserving: originalData, meetRoom: meetRoom),
            notifyAttendees: true
        )

        WidgetCenter.shared.reloadAllTimelines()
        return occurrenceId
    }
}
