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

@Observable
@MainActor
final class CalendarPeriodPagerScrollSync {
    var periods: CalendarPeriodCollection?
    var contentOffset = CGFloat.zero
}

struct CalendarPeriodPager<Content: View>: View {
    @Environment(\.calendar) private var calendar

    @State private var periods: CalendarPeriodCollection?
    @State private var visiblePeriod: Int?
    @State private var scrollPhase = ScrollPhase.idle

    let component: Calendar.Component
    var viewCount = 1
    var scrollBehavior = AnyScrollTargetBehavior(.viewAligned(limitBehavior: .alwaysByOne))
    var revealsNeighborsInSafeArea = false
    var scrollSync: CalendarPeriodPagerScrollSync?

    @Binding var date: Date

    @ViewBuilder let content: (Date) -> Content

    private var scrollAnchor: UnitPoint {
        return viewCount > 1 ? .leading : .center
    }

    var body: some View {
        VStack(spacing: 0) {
            if let periods {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 0) {
                        ForEach(periods) { period in
                            CalendarPeriodPage(period: period, content: content)
                                .containerRelativeFrame(.horizontal, count: viewCount, spacing: 0)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollIndicators(.hidden, axes: .horizontal)
                .horizontalSafeAreaClipped(!revealsNeighborsInSafeArea)
                .scrollTargetBehavior(scrollBehavior)
                .scrollPosition(id: $visiblePeriod, anchor: scrollAnchor)
                .onScrollGeometryChange(for: CGFloat.self) { scrollGeometry in
                    scrollGeometry.contentOffset.x
                } action: { _, contentOffset in
                    scrollSync?.contentOffset = contentOffset
                }
                .onScrollPhaseChange { previousPhase, phase in
                    scrollPhase = phase
                    guard previousPhase.isScrolling, phase == .idle else { return }
                    updateDate()
                    recenterPeriodsIfNeeded()
                }
                .id(periods.origin)
                .id(component)
                .id(calendar)
            }
        }
        .onChange(of: calendar, initial: true) { _, _ in
            resetPeriods()
        }
        .onChange(of: component) { _, _ in
            resetPeriods()
        }
        .onChange(of: visiblePeriod) { _, _ in
            guard scrollPhase == .interacting || scrollPhase == .decelerating else { return }
            updateDate()
        }
        .onChange(of: date) { _, date in
            if let periods, let index = periods.index(for: date) {
                let periodDate = periods[index].date
                if date != periodDate {
                    self.date = periodDate
                }
                guard visiblePeriod != index else { return }
                guard index + viewCount <= periods.endIndex else {
                    resetPeriods(around: periodDate)
                    return
                }

                var transaction = Transaction(animation: .default)
                transaction.disablesAnimations = visiblePeriod.map { abs(index - $0) > 1 } ?? true
                withTransaction(transaction) {
                    visiblePeriod = index
                }
            } else {
                resetPeriods()
            }
        }
    }

    private func resetPeriods(around origin: Date? = nil) {
        let periods = CalendarPeriodCollection(
            calendar: calendar,
            component: component,
            origin: origin ?? date,
            indices: CalendarPeriodOffsets.pager
        )
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            self.periods = periods
            scrollSync?.periods = periods
            scrollPhase = .idle
            visiblePeriod = 0
            date = periods.origin
        }
    }

    private func updateDate() {
        guard let index = visiblePeriod,
              let periods,
              periods.indices.contains(index) else { return }

        let date = periods[index].date
        guard self.date != date else { return }
        self.date = date
    }

    private func recenterPeriodsIfNeeded() {
        guard let index = visiblePeriod,
              let periods,
              periods.isNearEdge(index, margin: CalendarPeriodOffsets.pagerRecenterMargin) else { return }

        resetPeriods(around: periods[index].date)
    }
}

struct CalendarPeriodPage<Content: View>: View {
    let period: CalendarPeriodCollection.Period
    @ViewBuilder let content: (Date) -> Content

    var body: some View {
        content(period.date)
    }
}
