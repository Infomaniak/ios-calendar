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
import MultiplatformCalendar

public struct UIEventSummary: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let occurrenceId: String
    public let title: String
    public let location: String?
    public let status: EventStatus?
    public let colors: UIEventColor
    public let displayStartDate: Date
    public let displayEndDate: Date
    public let startDate: Date
    public let endDate: Date
    public let isAllDay: Bool
    public let hasAttendees: Bool
    public let hasMeetRoom: Bool
    public let hasBookableRoom: Bool
    public let myStatus: UIParticipationStatus?
    public let canEdit: Bool
    public let isRecurring: Bool

    public var displayTitle: AttributedString {
        title.formatted(.eventDisplayTitle.attributed)
    }

    public init(eventDaySlice: EventDaySlice) {
        let event = eventDaySlice.event
        self.init(
            event: event,
            id: "\(eventDaySlice.startPosition.index)-\(event.occurrenceIdValue)",
            displayStartDate: eventDaySlice.displayStartInstant().toNSDate(),
            displayEndDate: eventDaySlice.displayEndInstant().toNSDate(),
            startDate: event.timing.startInstantLocal().toNSDate(),
            endDate: event.timing.endInstantLocal().toNSDate(),
            isAllDay: eventDaySlice.isAllDay
        )
    }

    private init(
        event: EventSummary,
        id: String,
        displayStartDate: Date,
        displayEndDate: Date,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool
    ) {
        self.id = id
        occurrenceId = event.occurrenceIdValue
        title = event.title.trimmingCharacters(in: .whitespacesAndNewlines)
        location = event.location.flatMap { $0.isEmpty ? nil : $0 }
        status = event.status
        colors = UIEventColor(eventColors: event.colors)

        self.displayStartDate = displayStartDate
        self.displayEndDate = displayEndDate
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
        hasAttendees = event.hasAttendees
        hasMeetRoom = event.hasMeetRoom
        hasBookableRoom = event.isBookable
        canEdit = event.canEdit
        isRecurring = event.isRecurring
        if let status = event.myStatus {
            myStatus = UIParticipationStatus(participationStatus: status)
        } else {
            myStatus = nil
        }
    }
}

public extension UIEventSummary {
    internal init(details: UIEventDetails) {
        id = details.id
        occurrenceId = details.occurrenceId
        title = details.title
        if case .place(let text) = details.location {
            location = text
        } else {
            location = nil
        }
        status = details.status
        colors = details.colors
        displayStartDate = details.startDate
        displayEndDate = details.endDate
        startDate = details.startDate
        endDate = details.endDate
        isAllDay = details.isAllDay
        hasAttendees = !details.attendees.isEmpty
        hasMeetRoom = details.kMeetLink != nil
        if case .room = details.location {
            hasBookableRoom = true
        } else {
            hasBookableRoom = false
        }
        myStatus = details.user?.status
        canEdit = details.canEdit
        isRecurring = details.isOccurrence
    }

    static let preview = UIEventSummary(details: .preview)
    static let shortPreview = UIEventSummary(details: .shortPreview)
    static let mediumPreview = UIEventSummary(details: .mediumPreview)
    static let longPreview = UIEventSummary(details: .longPreview)
    static let random100Events = UIEventDetails.random100Events.map { UIEventSummary(details: $0) }
}
