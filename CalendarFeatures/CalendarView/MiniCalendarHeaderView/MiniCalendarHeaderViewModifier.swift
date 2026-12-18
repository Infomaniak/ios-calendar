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

struct MiniCalendarHeaderViewModifier: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var isExpanded = false
    @State private var barItems = [SafeAreaBarItem]()
    @State private var headerHeight: CGFloat = 0

    @Binding var selectedDate: Date

    let configuration: MiniCalendarHeaderConfiguration
    let pagerScrollSync: CalendarPeriodPagerScrollSync

    private var isSplitView: Bool {
        horizontalSizeClass == .regular
    }

    private var headerContent: MiniCalendarHeaderConfiguration.Content {
        return configuration.content(isExpanded: isExpanded && !isSplitView)
    }

    func body(content: Content) -> some View {
        Group {
            if #available(iOS 26.0, *) {
                content
                    .safeAreaBar(edge: .top, spacing: 0) {
                        Text(" ")
                            .frame(height: headerHeight)
                            .accessibilityHidden(true)
                    }
                    .overlay(alignment: .top) {
                        headerView(fixedVerticalSize: true)
                            .onGeometryChange(for: HeaderLayout.self) { [isExpanded] proxy in
                                HeaderLayout(isExpanded: isExpanded, height: proxy.size.height)
                            } action: { oldLayout, newLayout in
                                withAnimation(oldLayout.isExpanded != newLayout.isExpanded ? .default : nil) {
                                    headerHeight = newLayout.height
                                }
                            }
                    }
            } else {
                content
                    .safeAreaInset(edge: .top, spacing: 0) {
                        headerView(fixedVerticalSize: false)
                            .background(Material.bar)
                            .onAppear {
                                let navBarAppearance = UINavigationBarAppearance()
                                navBarAppearance.shadowImage = nil
                                navBarAppearance.shadowColor = nil
                                UINavigationBar.appearance().standardAppearance = navBarAppearance
                            }
                    }
            }
        }
        .toolbar {
            if #available(iOS 26.0, *) {
                ToolbarItem(placement: .principal) {
                    if isSplitView {
                        AnimatedTitleView(date: selectedDate, isExpanded: false, showChevron: false)
                    } else {
                        Button(action: toggleExpansion) {
                            AnimatedTitleView(date: selectedDate, isExpanded: isExpanded, showChevron: true)
                        }
                    }
                }
                .sharedBackgroundVisibility(.hidden)

                ToolbarItem(placement: .topBarTrailing) {
                    Spacer()
                        .frame(width: 96)
                }
                .sharedBackgroundVisibility(.hidden)
            } else {
                ToolbarItem(placement: .topBarLeading) {
                    if isSplitView {
                        AnimatedTitleView(date: selectedDate, isExpanded: false, showChevron: false)
                    } else {
                        Button(action: toggleExpansion) {
                            AnimatedTitleView(date: selectedDate, isExpanded: isExpanded, showChevron: true)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .adaptiveLeadingToolbarTitleAlignment()
        .onPreferenceChange(SafeAreaBarItemsKey.self) { items in
            barItems = items
        }
    }

    private func headerView(fixedVerticalSize: Bool) -> some View {
        VStack(spacing: 0) {
            MiniCalendarHeaderContentView(
                selectedDate: $selectedDate,
                content: headerContent,
                pagerScrollSync: pagerScrollSync
            )
            .fixedSize(horizontal: false, vertical: fixedVerticalSize)
            .mask {
                Rectangle()
                    .ignoresSafeArea(edges: .horizontal)
            }

            ForEach(barItems) { item in
                item.content
            }
        }
    }

    private func toggleExpansion() {
        withAnimation {
            isExpanded.toggle()
        }
    }
}

private struct HeaderLayout: Equatable {
    let isExpanded: Bool
    let height: CGFloat
}

private extension View {
    @ViewBuilder
    func adaptiveLeadingToolbarTitleAlignment() -> some View {
        if #available(iOS 27.2, *) {
            toolbarTitleAlignment(.leading)
        } else {
            self
        }
    }
}

struct MiniCalendarHeaderContentView: View {
    @Binding var selectedDate: Date

    let content: MiniCalendarHeaderConfiguration.Content
    let pagerScrollSync: CalendarPeriodPagerScrollSync

    private var spanLayout: MultipleDaysLayout? {
        guard case .miniCalendarAndMonthPicker(let spanLayout) = content else { return nil }
        return spanLayout
    }

    var body: some View {
        VStack(spacing: 0) {
            switch content {
            case .none:
                EmptyView()
            case .week, .miniCalendarAndMonthPicker:
                MiniCalendarView(
                    selectedDate: $selectedDate,
                    displayMode: content == .week ? .week : .month,
                    spanLayout: spanLayout
                )
            case .multipleDays(let layout):
                MultipleDaysHeaderView(layout: layout, date: selectedDate, pagerScrollSync: pagerScrollSync)
                    .id(layout)
            case .monthPicker:
                MonthPickerView(selectedDate: $selectedDate)
            }
        }
    }
}
