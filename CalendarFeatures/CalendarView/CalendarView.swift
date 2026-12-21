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
import CalendarResources
import DesignSystem
import ESDSSymbols
import SwiftUI

extension CalendarViewMode {
    var icon: Image {
        switch self {
        case .planning:
            return ESDSSymbols.rowsTwo.image
        case .day:
            return ESDSSymbols.rectangleOverlineUnderline.image
        case .threeDays:
            return ESDSSymbols.columnsThree.image
        case .week:
            return ESDSSymbols.columnsFour.image
        case .month:
            return ESDSSymbols.gridThreeTwo.image
        }
    }

    var localizedName: String {
        switch self {
        case .planning:
            return CalendarResourcesStrings.planningTitle
        case .day:
            return CalendarResourcesStrings.dayTitle
        case .threeDays:
            return CalendarResourcesStrings.threeDaysTitle
        case .week:
            return CalendarResourcesStrings.weekTitle
        case .month:
            return CalendarResourcesStrings.monthTitle
        }
    }
}

public struct CalendarView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.calendarAccounts) private var calendarAccounts
    @Environment(MainViewState.self) private var mainViewState

    @SceneStorage(SceneStorageKeys.selectedMode.rawValue)
    private var selectedMode = DefaultSceneValues.selectedMode

    @State private var multipleDaysPagerScrollSync = CalendarPeriodPagerScrollSync()

    public init() {}

    public var body: some View {
        @Bindable var mainViewState = mainViewState
        Group {
            switch selectedMode {
            case .planning:
                PlanningView(calendarAccounts: calendarAccounts)
            case .day:
                DaysView()
            case .week:
                MultipleDaysView(layout: .week, pagerScrollSync: multipleDaysPagerScrollSync)
            case .threeDays:
                MultipleDaysView(layout: .threeDays, pagerScrollSync: multipleDaysPagerScrollSync)
            case .month:
                MonthView()
            }
        }
        .modifier(MiniCalendarHeaderViewModifier(
            selectedDate: $mainViewState.selectedDate,
            configuration: selectedMode.miniCalendarHeaderConfiguration,
            pagerScrollSync: multipleDaysPagerScrollSync
        ))
        .toolbar {
            ToolbarItem(placement: .bottomBar) {
                Picker(selection: $selectedMode) {
                    ForEach(CalendarViewMode.allCases, id: \.self) { mode in
                        Label {
                            Text(mode.localizedName)
                        } icon: {
                            mode.icon
                        }
                        .tag(mode)
                    }
                } label: {
                    Label {
                        Text(selectedMode.localizedName)
                    } icon: {
                        selectedMode.icon
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }
            .adaptiveVerticalPreferredAxis()

            if #available(iOS 26.0, *) {
                ToolbarSpacer(.fixed, placement: .bottomBar)
            }

            ToolbarItem(placement: .bottomBar) {
                Button {
                    CalendarMatomoEvent.calendarNavigation(.goToToday).track()
                    mainViewState.showToday(calendar: calendar)
                } label: {
                    TodayIconView()
                        .frame(width: IKIconSize.large.rawValue, height: IKIconSize.large.rawValue)
                }
            }
            .adaptiveVerticalPreferredAxis()

            if #available(iOS 26.0, *) {
                ToolbarSpacer(.flexible, placement: .bottomBar)
            }

            ToolbarItem(placement: .bottomBar) {
                Button("New", systemImage: "plus") {
                    mainViewState.isShowingEventCreation = true
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.circle)
            }
        }
        .adaptiveVisibleBottomBarBackground()
        .eventInteractionsHost()
    }
}

private extension View {
    @ViewBuilder
    func adaptiveVisibleBottomBarBackground() -> some View {
        if #available(iOS 26.0, *) {
            self
        } else {
            toolbarBackground(.visible, for: .bottomBar)
        }
    }
}

private extension ToolbarContent {
    @ToolbarContentBuilder
    func adaptiveVerticalPreferredAxis() -> some ToolbarContent {
        if #available(iOS 27.1, *) {
            axisBehavior(.verticalPreferred)
        } else {
            self
        }
    }
}

#Preview {
    CalendarView()
}
