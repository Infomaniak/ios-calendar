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

import InfomaniakCoreCommonUI
import InfomaniakDI

public protocol MatomoEvent: Sendable {
    var category: String { get }
    var name: String { get }
}

public extension MatomoEvent {
    func track() {
        @InjectService var matomo: MatomoUtils
        matomo.track(eventWithCategory: category, name: name)
    }
}

public protocol MatomoCategoryEvent: MatomoEvent, RawRepresentable where RawValue == String {
    static var category: String { get }
}

public extension MatomoCategoryEvent {
    var category: String {
        Self.category
    }

    var name: String {
        rawValue
    }
}

private extension CalendarViewMode {
    var matomoName: String {
        switch self {
        case .planning:
            "planning"
        case .day:
            "day"
        case .threeDays, .week:
            "multiDays"
        case .month:
            "month"
        }
    }
}

public enum Matomo {
    public enum CalendarNavigation: String, MatomoCategoryEvent {
        public static let category = "calendarNavigation"
        case goToToday, selectDate
    }

    public enum EventActionKind: String, Sendable {
        case create, open, edit, delete, move
    }

    public struct EventAction: MatomoEvent {
        private let mode: CalendarViewMode
        private let kind: EventActionKind

        public init(mode: CalendarViewMode, kind: EventActionKind) {
            self.mode = mode
            self.kind = kind
        }

        public var category: String {
            "\(mode.matomoName)ViewEventAction"
        }

        public var name: String {
            kind.rawValue
        }
    }

    public struct CalendarView: MatomoEvent {
        private let mode: CalendarViewMode

        public init(mode: CalendarViewMode) {
            self.mode = mode
        }

        public var category: String {
            "calendarView"
        }

        public var name: String {
            mode.matomoName
        }
    }

    public enum CalendarList: String, MatomoCategoryEvent {
        public static let category = "calendarList"
        case open, select, toggleVisibility
    }

    public enum EventDetails: String, MatomoCategoryEvent {
        public static let category = "eventDetails"
        case openLink, openLocation
    }

    public enum EventQuickAction: String, MatomoCategoryEvent {
        public static let category = "eventQuickAction"
        case duplicate
    }

    public enum FormAction: String, Sendable {
        case open, cancel
    }

    public struct EventForm: MatomoEvent {
        private let isCreation: Bool
        private let action: FormAction

        public init(isCreation: Bool, action: FormAction) {
            self.isCreation = isCreation
            self.action = action
        }

        public var category: String {
            isCreation ? "eventCreationForm" : "eventEditForm"
        }

        public var name: String {
            action.rawValue
        }
    }

    public enum AttendeePicker: String, MatomoCategoryEvent {
        public static let category = "attendeePicker"
        case search, select, remove
    }

    public enum LocationPicker: String, MatomoCategoryEvent {
        public static let category = "locationPicker"
        case search, select
    }

    public enum Account: String, MatomoCategoryEvent {
        public static let category = "account"
        case add, remove, `switch`
    }

    public enum Settings: String, MatomoCategoryEvent {
        public static let category = "settings"
        case changeTheme, changeFirstDayOfWeek, changeDefaultEventDuration, changeTimeZone, changeNotifications
    }

    public enum Widget: String, MatomoCategoryEvent {
        public static let category = "widget"
        case openEvent
    }
}
