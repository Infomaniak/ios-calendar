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

struct TimelineGeometry {
    static let eventLayerVerticalInset = TimelineBackgroundView.Constants.verticalInset
        - TimelineBackgroundView.Constants.indexHeight / 2

    let pointsPerHour: CGFloat
    let hours: CGFloat
    let visibleHeight: CGFloat

    var contentHeight: CGFloat {
        hours * pointsPerHour + 2 * TimelineBackgroundView.Constants.verticalInset
    }

    func zoomed(by magnification: CGFloat, at anchor: CGFloat, scrollOffset: CGFloat) -> (geometry: Self, scrollOffset: CGFloat) {
        let sensitivity: CGFloat = 0.66
        let scale = 1 + (magnification - 1) * sensitivity
        let geometry = Self(
            pointsPerHour: TimelineViewConstants.PointsPerHour.clamped(pointsPerHour * scale),
            hours: hours,
            visibleHeight: visibleHeight
        )
        let inset = TimelineBackgroundView.Constants.verticalInset
        let focusHour = min(max((scrollOffset + anchor - inset) / pointsPerHour, 0), hours)
        let offset = focusHour * geometry.pointsPerHour + inset - anchor
        return (geometry, geometry.clampedScrollOffset(offset))
    }

    var eventLayoutPadding: EdgeInsets {
        return EdgeInsets(
            top: Self.eventLayerVerticalInset,
            leading: TimelineBackgroundView.Constants.leadingInset,
            bottom: Self.eventLayerVerticalInset,
            trailing: 0
        )
    }

    func yPosition(for date: Date, calendar: Calendar) -> CGFloat {
        let elapsedHours = date.timeIntervalSince(calendar.startOfDay(for: date)) / 3600
        return elapsedHours * pointsPerHour + TimelineBackgroundView.Constants.verticalInset
    }

    func centeredScrollOffset(for date: Date, calendar: Calendar) -> CGFloat {
        clampedScrollOffset(yPosition(for: date, calendar: calendar) - visibleHeight / 2)
    }

    private func clampedScrollOffset(_ offset: CGFloat) -> CGFloat {
        min(max(offset, 0), max(contentHeight - visibleHeight, 0))
    }
}

extension Binding where Value == ScrollPosition {
    @discardableResult
    func scrollTo(
        time: Date,
        in geometry: TimelineGeometry,
        calendar: Calendar,
        animation: Animation? = .default
    ) -> Bool {
        guard geometry.visibleHeight > 0 else { return false }
        withAnimation(animation) {
            wrappedValue.scrollTo(y: geometry.centeredScrollOffset(for: time, calendar: calendar))
        }
        return true
    }
}
