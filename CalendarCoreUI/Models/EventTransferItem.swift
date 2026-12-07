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
import CalendarResources
import CoreTransferable
import Foundation
import UniformTypeIdentifiers

public extension UTType {
    static let infomaniakCalendarEvent = UTType(exportedAs: "com.infomaniak.calendar.event")
    static let ics = UTType(filenameExtension: "ics", conformingTo: .data) ?? .data
}

public struct EventTransferItem: Codable, Hashable, Identifiable, Sendable {
    public let occurrenceId: String
    public let title: String
    public let location: String?
    public let startDate: Date
    public let endDate: Date
    public let isAllDay: Bool

    public var id: String {
        return occurrenceId
    }

    public var plainTextDescription: String {
        let dates: String
        if isAllDay {
            let lastDay = max(endDate.addingTimeInterval(-1), startDate)
            dates = (startDate ..< lastDay).formatted(.interval.weekday(.wide).day().month(.wide).year())
        } else {
            dates = (startDate ..< endDate).formatted(.interval.weekday(.wide).day().month(.wide).year().hour().minute())
        }

        return [title, dates, location]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    private var icsFileName: String {
        let name = title.filter { !"/:".contains($0) }.trimmingCharacters(in: .whitespacesAndNewlines)
        return "\(name.isEmpty ? CalendarResourcesStrings.eventUntitledLabel : name).ics"
    }

    public init(event: UIEventSummary) {
        occurrenceId = event.occurrenceId
        title = event.title
        location = event.location
        startDate = event.startDate
        endDate = event.endDate
        isAllDay = event.isAllDay
    }
}

extension EventTransferItem: Transferable {
    public static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .infomaniakCalendarEvent)
            .visibility(.ownProcess)

        DataRepresentation(exportedContentType: .ics) { item in
            try await GetEventIcsUseCase().execute(occurrenceId: item.occurrenceId)
        }
        .suggestedFileName { $0.icsFileName }

        ProxyRepresentation(exporting: \.plainTextDescription)
    }
}
