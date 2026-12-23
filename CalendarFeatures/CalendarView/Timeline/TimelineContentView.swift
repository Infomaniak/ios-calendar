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

        static func clamped(_ value: CGFloat) -> CGFloat {
            return min(max(value, minimum), maximum)
        }
    }
}

struct TimelineContentView<EventContent: View, Overlay: View>: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.scenePhase) private var scenePhase

    @GestureState private var pinch: MagnifyGesture.Value?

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

    private var initialGeometry: TimelineGeometry {
        return TimelineGeometry(
            pointsPerHour: pointsPerHour,
            hours: maximumElapsedHours,
            visibleHeight: visibleHeight
        )
    }

    private var pinchZoom: (geometry: TimelineGeometry, scrollOffset: CGFloat)? {
        return pinch.map {
            initialGeometry.zoomed(by: $0.magnification, at: $0.startLocation.y, scrollOffset: scrollOffset)
        }
    }

    private var geometry: TimelineGeometry {
        return pinchZoom?.geometry ?? initialGeometry
    }

    var body: some View {
        ScrollView {
            ZStack(alignment: .topLeading) {
                TimelineBackgroundView(
                    date: date,
                    pointsPerHour: geometry.pointsPerHour,
                    leadingOffset: TimelineBackgroundView.Constants.leadingInset,
                    verticalOffset: TimelineBackgroundView.Constants.verticalInset
                )
                .ignoresSafeArea(.container, edges: extendsHourDividersIntoSafeArea ? .trailing : [])
                .overlay(alignment: .topLeading) {
                    TimelineMinutesView(geometry: geometry)
                }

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
            .frame(height: geometry.contentHeight)
            .offset(y: pinchZoom.map { scrollOffset - $0.scrollOffset } ?? 0)
            .frame(height: initialGeometry.contentHeight, alignment: .top)
        }
        .contentMargins(.vertical, IKPadding.small, for: .scrollContent)
        .onGeometryChange(for: CGFloat.self) { proxy in
            max(proxy.size.height - IKPadding.small * 2, 0)
        } action: { newHeight in
            visibleHeight = newHeight
            autoScroller?.visibleHeight = newHeight
        }
        .onChange(of: initialGeometry.contentHeight) { _, newContentHeight in
            autoScroller?.contentHeight = newContentHeight
        }
        .onAppear {
            let autoScroller = TimelineAutoScroller()
            autoScroller.visibleHeight = visibleHeight
            autoScroller.contentHeight = initialGeometry.contentHeight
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
        .highPriorityGesture(
            MagnifyGesture()
                .updating($pinch) { value, state, _ in
                    state = value
                }
                .onEnded { value in
                    let zoom = initialGeometry.zoomed(
                        by: value.magnification,
                        at: value.startLocation.y,
                        scrollOffset: scrollOffset
                    )
                    pointsPerHour = zoom.geometry.pointsPerHour
                    scrollPosition.scrollTo(y: zoom.scrollOffset)
                }
        )
    }
}

extension EventInteractionModel {
    func gutterTime(in calendar: Calendar) -> Date? {
        guard placeholder?.isAllDay == false, let activeTime,
              calendar.component(.minute, from: activeTime) != 0 else { return nil }
        return activeTime
    }
}

private struct TimelineMinutesView: View {
    private typealias Constants = TimelineBackgroundView.Constants

    @Environment(\.calendar) private var calendar
    @Environment(EventInteractionModel.self) private var interaction

    let geometry: TimelineGeometry

    var body: some View {
        if let time = interaction.gutterTime(in: calendar), let placeholder = interaction.placeholder {
            Text(verbatim: ":\(time.formatted(.dateTime.minute(.twoDigits)))")
                .font(Constants.labelFont)
                .foregroundStyle(placeholder.colors.sourceColor)
                .frame(width: Constants.leadingInset - Constants.labelSpacing, height: Constants.verticalInset * 2)
                .offset(y: geometry.yPosition(for: time, calendar: calendar) - Constants.verticalInset)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
