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

struct CalendarPeriodPagerMirror<Content: View>: View {
    let scrollSync: CalendarPeriodPagerScrollSync
    var viewCount = 1
    var revealsNeighborsInSafeArea = false

    @ViewBuilder let content: (Date) -> Content

    var body: some View {
        if let periods = scrollSync.periods {
            CalendarPeriodMirrorScrollView(
                periods: periods,
                scrollSync: scrollSync,
                viewCount: viewCount,
                revealsNeighborsInSafeArea: revealsNeighborsInSafeArea,
                content: content
            )
            .id(periods.origin)
        }
    }
}

private struct CalendarPeriodMirrorScrollView<Content: View>: View {
    let periods: CalendarPeriodCollection
    let scrollSync: CalendarPeriodPagerScrollSync
    let viewCount: Int
    let revealsNeighborsInSafeArea: Bool
    let content: (Date) -> Content

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(periods) { period in
                    CalendarPeriodPage(period: period, content: content)
                        .containerRelativeFrame(.horizontal, count: viewCount, spacing: 0)
                }
            }
        }
        .scrollIndicators(.hidden, axes: .horizontal)
        .scrollDisabled(true)
        .horizontalSafeAreaClipped(!revealsNeighborsInSafeArea)
        .modifier(MirrorScrollOffsetModifier(scrollSync: scrollSync))
    }
}

private struct MirrorScrollOffsetModifier: ViewModifier {
    @State private var scrollPosition = ScrollPosition(x: 0)

    let scrollSync: CalendarPeriodPagerScrollSync

    func body(content: Content) -> some View {
        content
            .scrollPosition($scrollPosition)
            // Restored headers must apply the pixel offset after their viewport has been laid out.
            .onScrollGeometryChange(for: CGSize.self) { geometry in
                geometry.containerSize
            } action: { _, _ in
                scrollPosition.scrollTo(x: scrollSync.contentOffset)
            }
            .onChange(of: scrollSync.contentOffset) { _, contentOffset in
                scrollPosition.scrollTo(x: contentOffset)
            }
    }
}
