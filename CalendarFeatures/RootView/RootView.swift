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
import CalendarMainView
import CalendarOnboardingView
import CalendarPreloadingView
import SwiftUI

public struct RootView: View {
    @AppStorage(UserDefaults.shared.key(.firstWeekday), store: .shared)
    private var firstWeekday = DefaultPreferences.firstWeekday
    @AppStorage(UserDefaults.shared.key(.customTimeZoneIdentifier), store: .shared)
    private var customTimeZoneIdentifier: String?

    @Environment(RootViewState.self) private var rootViewState

    @State private var mainViewState = MainViewState()

    private var calendar: Calendar {
        var calendar = Calendar.autoupdatingCurrent
        calendar.firstWeekday = firstWeekday
        if let customTimeZoneIdentifier,
           let customTimeZone = TimeZone(identifier: customTimeZoneIdentifier) {
            calendar.timeZone = customTimeZone
        }
        return calendar
    }

    public init() {}

    public var body: some View {
        ZStack {
            switch rootViewState.state {
            case .mainView(let accounts):
                MainView()
                    .environment(\.calendarAccounts, accounts)
                    .environment(mainViewState)
            case .onboarding:
                OnboardingView()
            case .preloading:
                PreloadingView()
            }
        }
        .environment(\.calendar, calendar)
        .environment(\.timeZone, calendar.timeZone)
    }
}

#Preview {
    RootView()
        .environment(RootViewState.previewMainView)
        .environment(UniversalLinksState())
}
