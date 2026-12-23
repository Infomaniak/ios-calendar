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
import SwiftUI

struct DayView: View {
    @Environment(\.calendar) private var calendar
    @Environment(DaysViewModel.self) private var daysViewModel

    let date: Date

    var body: some View {
        DayContentView(date: date, layout: daysViewModel.layout(for: date, calendar: calendar))
    }
}

struct DayContentView: View {
    @Environment(\.calendar) private var calendar
    @Environment(EventInteractionModel.self) private var interaction
    @Environment(MainViewState.self) private var mainViewState

    @SceneStorage(SceneStorageKeys.dayViewScrollPosition.rawValue)
    private var storedScrollPosition = DefaultSceneValues.dayViewScrollPosition

    @State private var scrollPosition = ScrollPosition()
    @State private var scrollOffset = CGFloat.zero

    let date: Date
    let layout: TimelineEventLayout?

    private var isSelected: Bool {
        return calendar.isDate(date, inSameDayAs: mainViewState.selectedDate)
    }

    var body: some View {
        TimelineContentView(scrollPosition: $scrollPosition, scrollOffset: $scrollOffset, date: date) { geometry in
            TimelineEventsView(layout: layout, pointsPerHour: geometry.pointsPerHour, spacing: IKPadding.micro, indent: 12)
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
                          !calendar.isDate(date, inSameDayAs: oldSelectedDate)
                    else { return }

                    scrollToCorrectPosition(geometry)
                }
                .onChange(of: mainViewState.todayScrollRequest) { _, request in
                    guard let request, calendar.isDate(date, inSameDayAs: request.date) else { return }
                    $scrollPosition.scrollTo(time: request.date, in: geometry, calendar: calendar)
                }
        } overlay: { geometry in
            TimelineView(.everyMinute) { timeline in
                timelineIndicator(date: timeline.date, calendar: calendar, geometry: geometry)
            }
        }
        .onChange(of: scrollOffset) { _, newValue in
            guard isSelected else { return }
            storedScrollPosition = Double(newValue)
        }
    }

    @ViewBuilder
    private func timelineIndicator(date: Date, calendar: Calendar, geometry: TimelineGeometry) -> some View {
        if calendar.isDate(self.date, inSameDayAs: date) {
            let hideTime = overlapsStartMinutes(date: date, geometry: geometry)
            TimelineIndicatorView(date: hideTime ? nil : date)
                .padding(.leading, hideTime ? TimelineBackgroundView.Constants.leadingInset : 0)
                .padding(.leading, value: .medium)
                .visualEffect { content, proxy in
                    content
                        .offset(y: -proxy.size.height / 2 + geometry.yPosition(for: date, calendar: calendar))
                }
        }
    }

    private func overlapsStartMinutes(date: Date, geometry: TimelineGeometry) -> Bool {
        guard let placeholder = interaction.placeholder, placeholder.showsStartMinutes(in: calendar) else { return false }

        let distance = abs(placeholder.start.timeIntervalSince(date)) / 3600 * geometry.pointsPerHour
        return distance < TimelineBackgroundView.Constants.labelFontSize * 2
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
    DayContentView(
        date: .now,
        layout: Calendar.current.dateInterval(of: .day, for: .now).map {
            TimelineEventLayout(events: [.preview, .shortPreview], day: $0)
        }
    )
    .environment(MainViewState())
    .environment(EventInteractionModel())
}
