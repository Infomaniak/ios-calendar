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

import SwiftUI

struct TimelineEventsView: View {
    let layout: TimelineEventLayout?
    let pointsPerHour: CGFloat
    let spacing: CGFloat
    let indent: CGFloat

    var body: some View {
        let placements = layout?.placements ?? []
        TimelineCardsLayout(placements: placements, pointsPerHour: pointsPerHour, spacing: spacing, indent: indent) {
            ForEach(placements) { placement in
                EventDetailsPopoverButton(event: placement.event, hasContextMenu: true) {
                    DayEventView(event: placement.event, maxVisibleHeight: placement.visibleHeight(pointsPerHour: pointsPerHour))
                        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
                        .clipped()
                        .contentShape(.rect)
                }
                .eventDraggable(placement.event)
            }
        }
        .clipped()
    }
}

private struct TimelineCardsLayout: Layout {
    let placements: [TimelineEventLayout.Placement]
    let pointsPerHour: CGFloat
    let spacing: CGFloat
    let indent: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, placement) in zip(subviews, placements) {
            let frame = placement.frame(width: bounds.width, pointsPerHour: pointsPerHour, spacing: spacing, indent: indent)
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                anchor: .topLeading,
                proposal: ProposedViewSize(frame.size)
            )
        }
    }
}
