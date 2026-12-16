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

import DesignSystem
import SwiftUI

enum TimelineViewConstants {
    enum PointsPerHour {
        static let minimum: CGFloat = 48
        static let `default`: CGFloat = 64
        static let maximum: CGFloat = 112

        static let horizontalRelayoutStep: CGFloat = 8

        static func clamped(_ value: CGFloat) -> CGFloat {
            return min(max(value, minimum), maximum)
        }
    }
}

struct TimelineContentView<EventContent: View, Overlay: View>: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.scenePhase) private var scenePhase

    @State private var currentMagnification: CGFloat = 1.0
    @State private var pointsPerHour = TimelineViewConstants.PointsPerHour.default
    @State private var visibleHeight = CGFloat.zero
    @State private var autoScroller: TimelineAutoScroller?

    @Binding var scrollPosition: ScrollPosition
    @Binding var scrollOffset: CGFloat

    let date: Date
    var leadingPadding: CGFloat = IKPadding.medium
    var trailingPadding: CGFloat = IKPadding.medium
    var extendsHourDividersIntoSafeArea = false
    @ViewBuilder let eventContent: (TimelineGeometry) -> EventContent
    @ViewBuilder let overlay: (TimelineGeometry) -> Overlay

    private var maximumElapsedHours: CGFloat {
        let startOfDay = calendar.startOfDay(for: date)
        guard let startOfNextDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) else {
            return 0
        }

        return startOfNextDay.timeIntervalSince(startOfDay) / 3600
    }

    private var effectivePointsPerHour: CGFloat {
        return TimelineViewConstants.PointsPerHour.clamped(pointsPerHour * currentMagnification)
    }

    private var contentHeight: CGFloat {
        return maximumElapsedHours * effectivePointsPerHour + TimelineBackgroundView.Constants.verticalInset * 2
    }

    var body: some View {
        ScrollView {
            GeometryReader { _ in
                let geometry = TimelineGeometry(
                    startOfDay: calendar.startOfDay(for: date),
                    pointsPerHour: effectivePointsPerHour,
                    contentHeight: contentHeight,
                    visibleHeight: visibleHeight
                )

                ZStack(alignment: .topLeading) {
                    TimelineBackgroundView(
                        date: date,
                        pointsPerHour: geometry.pointsPerHour,
                        leadingOffset: TimelineBackgroundView.Constants.leadingInset,
                        verticalOffset: TimelineBackgroundView.Constants.verticalInset
                    )
                    .ignoresSafeArea(.container, edges: extendsHourDividersIntoSafeArea ? .trailing : [])

                    eventContent(geometry)
                        .padding(geometry.eventLayoutPadding)
                        .environment(\.timelineAutoScroller, autoScroller)
                }
                .padding(.leading, leadingPadding)
                .padding(.trailing, trailingPadding)
                .overlay(alignment: .topLeading) {
                    overlay(geometry)
                        .allowsHitTesting(false)
                }
            }
            .frame(height: contentHeight)
        }
        .contentMargins(.vertical, IKPadding.small, for: .scrollContent)
        .onGeometryChange(for: CGFloat.self) { proxy in
            max(proxy.size.height - IKPadding.small * 2, 0)
        } action: { newHeight in
            visibleHeight = newHeight
            autoScroller?.visibleHeight = newHeight
        }
        .onChange(of: contentHeight) { _, newContentHeight in
            autoScroller?.contentHeight = newContentHeight
        }
        .onAppear {
            let autoScroller = TimelineAutoScroller()
            autoScroller.visibleHeight = visibleHeight
            autoScroller.contentHeight = contentHeight
            autoScroller.scrollOffset = scrollOffset
            autoScroller.scrollTo = { [scrollPosition = $scrollPosition] offset in
                scrollPosition.wrappedValue.scrollTo(y: offset)
            }
            self.autoScroller = autoScroller
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                autoScroller?.stop()
            }
        }
        .onDisappear {
            autoScroller?.stop()
            autoScroller?.scrollTo = nil
            autoScroller = nil
        }
        .scrollPosition($scrollPosition)
        .onScrollGeometryChange(for: CGFloat.self) { scrollProxy in
            scrollProxy.contentOffset.y + scrollProxy.contentInsets.top
        } action: { _, offset in
            scrollOffset = offset
            autoScroller?.scrollOffset = offset
        }
        .timelineZoom(
            pointsPerHour: $pointsPerHour,
            currentMagnification: $currentMagnification,
            scrollPosition: $scrollPosition,
            date: date,
            scrollOffset: scrollOffset,
            maximumElapsedHours: maximumElapsedHours
        )
    }
}
