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

import Foundation

public struct TodayScrollRequest: Equatable, Sendable {
    public let id = UUID()
    public let date: Date
}

@MainActor
@Observable
public final class MainViewState {
    public var selectedDate: Date
    public var presentedEvent: UIEventSummary?
    /// Identifies the view that presents `presentedEvent`, as an event can be displayed by several views.
    public var presentedEventSourceId: UUID?

    public var isShowingEventCreation = false

    public private(set) var todayScrollRequest: TodayScrollRequest?

    public init(selectedDate: Date = Date()) {
        self.selectedDate = selectedDate
    }

    public func showToday(calendar: Calendar) {
        let now = Date()
        selectedDate = calendar.startOfDay(for: now)
        todayScrollRequest = TodayScrollRequest(date: now)
    }
}
