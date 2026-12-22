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

import CalendarResources
import Foundation
import InfomaniakDI
import MultiplatformCalendar
import OSLog

public struct EventDraftValidator: Sendable {
    public enum ValidationError: LocalizedError, Hashable, CaseIterable {
        case titleTooLong
        case descriptionTooLong
        case tooManyAttendees
        case missingCalendar
        case invalidDates
        case invalidMeetRoomUrl

        public var errorDescription: String {
            switch self {
            case .titleTooLong, .descriptionTooLong:
                return CalendarResourcesStrings.eventValidationCharacterLimitExceeded
            case .tooManyAttendees:
                return CalendarResourcesStrings.eventValidationTooManyAttendees(maximumAttendeeCount)
            case .missingCalendar:
                return CalendarResourcesStrings.eventValidationMissingCalendar
            case .invalidDates:
                return CalendarResourcesStrings.eventValidationInvalidDates
            case .invalidMeetRoomUrl:
                return CalendarResourcesStrings.invalidLinkError
            }
        }
    }

    public struct ValidationErrors: LocalizedError, Equatable {
        public let errors: Set<ValidationError>

        public var errorDescription: String? {
            ValidationError.allCases
                .filter(errors.contains)
                .map(\.errorDescription)
                .joined(separator: "\n")
        }
    }

    private static let logger = Logger(category: "EventDraftValidator")

    public static let maximumTitleCharacterCount = 150
    public static let maximumDescriptionCharacterCount = 10000
    public static let maximumAttendeeCount = 100

    public init() {}

    public func validate(_ draft: EventDraft) async throws -> Set<ValidationError> {
        var errors = Set<ValidationError>()

        if draft.title.count > Self.maximumTitleCharacterCount {
            errors.insert(.titleTooLong)
        }

        if draft.description.count > Self.maximumDescriptionCharacterCount {
            errors.insert(.descriptionTooLong)
        }

        if let attendeesError = validateAttendees(draft.attendees) {
            errors.insert(attendeesError)
        }

        if draft.calendarId?.isEmpty != false {
            errors.insert(.missingCalendar)
        }

        if draft.endDate < draft.startDate {
            errors.insert(.invalidDates)
        }

        if try await !isValidMeetRoomUrl(draft.meetRoomUrl, calendarId: draft.calendarId) {
            errors.insert(.invalidMeetRoomUrl)
        }

        return errors
    }

    public func validateAttendees(_ attendees: [Attendee]) -> ValidationError? {
        guard attendees.count > Self.maximumAttendeeCount else { return nil }
        return .tooManyAttendees
    }

    /// Only throws `CancellationError`; other SDK failures don't flag the URL as invalid.
    private func isValidMeetRoomUrl(_ meetRoomUrl: String?, calendarId: String?) async throws -> Bool {
        guard let meetRoomUrl, let calendarId, !calendarId.isEmpty else { return true }

        do {
            @InjectService var calendarSDK: CalendarCoreGraph
            return try await calendarSDK.calendarManager.isValidMeetRoomUrl(calendarId: calendarId, url: meetRoomUrl).boolValue
        } catch {
            try Task.checkCancellation()
            Self.logger.error("Failed to validate kMeet room URL: \(error.localizedDescription)")
            return true
        }
    }
}
