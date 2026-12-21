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

import CalendarCoreUI
import DesignSystem
import SwiftUI

struct DayEventView: View {
    let title: AttributedString
    let location: String?
    let timeBounds: Range<Date>
    let icons: EventIconsView
    let cellStyle: EventCellStyle
    let height: CGFloat?
    let maxVisibleHeight: CGFloat?

    init(event: UIEventSummary, maxVisibleHeight: CGFloat?) {
        title = event.displayTitle
        location = event.location
        timeBounds = event.displayStartDate ..< event.displayEndDate
        icons = EventIconsView(event: event)
        cellStyle = EventCellStyle(event: event)
        height = nil
        self.maxVisibleHeight = maxVisibleHeight
    }

    init(placeholder: EventPlaceholder, visibleDuration: TimeInterval, pointsPerHour: CGFloat) {
        title = placeholder.title.formatted(.eventDisplayTitle.attributed)
        location = placeholder.location
        timeBounds = placeholder.start ..< placeholder.end
        icons = EventIconsView(
            hasLocation: placeholder.location != nil,
            hasBookableRoom: placeholder.hasBookableRoom,
            hasMeetRoom: placeholder.hasMeetRoom,
            hasAttendees: placeholder.hasAttendees
        )
        cellStyle = EventCellStyle(event: placeholder)
        height = TimelineEventLayout.preferredHeight(duration: visibleDuration, pointsPerHour: pointsPerHour)
        maxVisibleHeight = nil
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            largeCell
            mediumCell
            smallCell
            compactCell
            ultraCompactCell
        }
        .frame(maxHeight: maxVisibleHeight ?? .infinity, alignment: .top)
        .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
        .frame(height: height, alignment: .top)
        .modifier(cellStyle)
    }

    private var largeCell: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top) {
                Text(title)
                    .font(.caption.bold())
                    .frame(maxWidth: .infinity, alignment: .leading)

                icons
            }

            if let location {
                Text(location)
                    .font(.caption2)
                    .lineLimit(1)
            }

            Text(timeBounds, format: .eventTimeBounds)
                .font(.caption2)
        }
        .padding(.vertical, 4)
        .padding(.trailing, 8)
    }

    private var mediumCell: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top) {
                Text(title)
                    .font(.caption.bold())
                    .frame(maxWidth: .infinity, alignment: .leading)

                icons
            }

            if let location {
                Text(location)
                    .font(.caption2)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 4)
        .padding(.trailing, 8)
    }

    private var smallCell: some View {
        HStack(alignment: .top) {
            Text(title)
                .font(.caption.bold())
                .frame(maxWidth: .infinity, alignment: .leading)

            icons
        }
        .padding(.vertical, 4)
        .padding(.trailing, 8)
    }

    private var compactCell: some View {
        Text(title)
            .font(.caption.bold())
            .padding(.vertical, 4)
            .padding(.trailing, 2)
    }

    private var ultraCompactCell: some View {
        Text(title)
            .font(.caption.bold())
            .minimumScaleFactor(0.9)
            .padding(.vertical, 1)
            .padding(.trailing, 2)
    }
}

#Preview {
    VStack {
        DayEventView(event: .mediumPreview, maxVisibleHeight: nil).frame(height: 64)
        DayEventView(event: .preview, maxVisibleHeight: nil).frame(height: 128)
        DayEventView(event: .shortPreview, maxVisibleHeight: nil).frame(height: 16)
    }
    .padding()
    .frame(maxHeight: .infinity)
    .background(.gray.opacity(0.2))
}
