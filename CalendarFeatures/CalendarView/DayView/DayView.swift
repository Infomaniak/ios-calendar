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
import CalendarCoreUI
import DesignSystem
import ESDSFoundation
import Eventually
import SwiftUI

struct DayView: View {
    @Environment(\.calendar) private var calendar
    @Environment(DaysViewModel.self) private var daysViewModel

    let date: Date

    var body: some View {
        DayContentView(
            date: date,
            events: daysViewModel.events(for: date, calendar: calendar),
            allDayEvents: daysViewModel.allDayEvents(for: date, calendar: calendar)
        )
    }
}

struct DayContentView: View {
    enum Constants {
        static let layoutHorizontalSpacing = IKPadding.micro
        static let layoutVerticalSpacing: CGFloat = 1.5
    }

    @Environment(\.calendar) private var calendar
    @Environment(MainViewState.self) private var mainViewState

    @SceneStorage(SceneStorageKeys.dayViewScrollPosition.rawValue)
    private var storedScrollPosition = DefaultSceneValues.dayViewScrollPosition

    @State private var scrollPosition = ScrollPosition()
    @State private var scrollOffset = CGFloat.zero

    @State private var coveredTextHeights: [Int: CGFloat] = [:]

    let date: Date
    let events: [UIEventSummary]
    let allDayEvents: [UIEventSummary]

    private var isSelected: Bool {
        return calendar.isDate(date, inSameDayAs: mainViewState.selectedDate)
    }

    var body: some View {
        TimelineContentView(scrollPosition: $scrollPosition, scrollOffset: $scrollOffset, date: date) { geometry in
            EventuallyLayout(
                startOfDay: geometry.startOfDay,
                hourSlotHeight: geometry.pointsPerHour,
                horizontalHourSlotHeight: geometry.horizontalLayoutPointsPerHour,
                config: .init(
                    hSpacing: Constants.layoutHorizontalSpacing,
                    hPadding: 12,
                    vSpacing: Constants.layoutVerticalSpacing
                ),
                onCoveredIndicesChange: onCoveredIndicesChange
            ) {
                ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                    EventDetailsPopoverButton(event: event, hasContextMenu: true) {
                        DayEventView(
                            event: event,
                            pointsPerHour: geometry.pointsPerHour,
                            maxVisibleHeight: coveredTextHeights[index]
                        )
                    }
                    .eventDraggable(event)
                    .eventuallyDateIntervalLayout(DateInterval(start: event.displayStartDate, end: event.displayEndDate))
                }
            }
            .timelineInteractions(date: date, pointsPerHour: geometry.pointsPerHour)
            .creationPage(rows: [[date]])
            .onAppear {
                scrollToCorrectPosition(geometry)
            }
            .onChange(of: geometry.visibleHeight) { oldHeight, newHeight in
                guard oldHeight == 0, newHeight > 0 else { return }
                scrollToCorrectPosition(geometry)
            }
            .onChange(of: mainViewState.selectedDate) { oldSelectedDate, selectedDate in
                guard calendar.isDate(date, inSameDayAs: selectedDate),
                      !calendar.isDate(date, inSameDayAs: oldSelectedDate) else { return }
                scrollToCorrectPosition(geometry)
            }
            .onChange(of: mainViewState.todayScrollRequest) { _, request in
                guard let request, calendar.isDate(date, inSameDayAs: request.date) else { return }
                $scrollPosition.scrollTo(time: request.date, in: geometry, calendar: calendar)
            }
        } overlay: { geometry in
            TimelineView(.everyMinute) { timeline in
                timelineIndicator(date: timeline.date, geometry: geometry)
            }
        }
        .onChange(of: scrollOffset) { _, newValue in
            guard isSelected else { return }
            storedScrollPosition = Double(newValue)
        }
        .additionalSafeAreaBarView(id: date, version: allDayEvents, isActive: isSelected) {
            DayHeaderView(events: allDayEvents, date: date)
                .padding(.horizontal, value: .medium)
        }
    }

    @ViewBuilder
    private func timelineIndicator(date: Date, geometry: TimelineGeometry) -> some View {
        let localCalendar = calendar

        if calendar.isDate(self.date, inSameDayAs: date) {
            TimelineIndicatorView(date: date)
                .padding(.leading, value: .medium)
                .visualEffect { content, proxy in
                    content
                        .offset(y: -proxy.size.height / 2 + geometry.yPosition(for: date, calendar: localCalendar))
                }
        }
    }

    private func onCoveredIndicesChange(textHeights: [Int: CGFloat]) {
        guard coveredTextHeights != textHeights else { return }
        coveredTextHeights = textHeights
    }

    private func scrollToCorrectPosition(_ geometry: TimelineGeometry) {
        if calendar.isDate(date, inSameDayAs: .now) {
            $scrollPosition.scrollTo(time: .now, in: geometry, calendar: calendar)
        } else {
            scrollPosition.scrollTo(y: storedScrollPosition)
        }
    }
}

#Preview {
    DayContentView(date: .now, events: [.preview, .preview], allDayEvents: [])
        .environment(MainViewState())
        .environment(EventInteractionModel())
}
