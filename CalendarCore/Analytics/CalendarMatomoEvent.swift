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

public enum CalendarMatomoEvent: Sendable {
    public enum ViewOrigin: Equatable, Sendable {
        case day
        case multiDays
        case month
        case planning

        var eventActionCategory: String {
            switch self {
            case .day:
                "dayViewEventAction"
            case .multiDays:
                "multiDaysViewEventAction"
            case .month:
                "monthViewEventAction"
            case .planning:
                "planningViewEventAction"
            }
        }
    }

    public enum EventAction: String, Sendable {
        case create
        case open
        case edit
        case delete
        case move
    }

    public enum CalendarView: String, Sendable {
        case day
        case multiDays
        case month
        case planning
    }

    public enum CalendarNavigation: String, Sendable {
        case goToToday
        case selectDate
    }

    public enum CalendarListAction: String, Sendable {
        case open
        case select
        case toggleVisibility
    }

    public enum EventDetailsAction: String, Sendable {
        case openLink
        case openLocation
    }

    public enum EventQuickAction: String, Sendable {
        case duplicate
    }

    public enum FormAction: String, Sendable {
        case open
        case cancel
    }

    public enum AttendeePickerAction: String, Sendable {
        case search
        case select
        case remove
    }

    public enum LocationPickerAction: String, Sendable {
        case search
        case select
    }

    public enum AccountAction: String, Sendable {
        case add
        case remove
        case `switch`
    }

    public enum SettingsAction: String, Sendable {
        case changeTheme
        case changeFirstDayOfWeek
        case changeDefaultEventDuration
        case changeTimeZone
        case changeNotifications
    }

    public enum WidgetAction: String, Sendable {
        case openEvent
    }

    case calendarView(CalendarView)
    case calendarNavigation(CalendarNavigation)
    case eventAction(origin: ViewOrigin, action: EventAction)
    case calendarList(CalendarListAction)
    case eventDetails(EventDetailsAction)
    case eventQuickAction(EventQuickAction)
    case eventCreationForm(FormAction)
    case eventEditForm(FormAction)
    case attendeePicker(AttendeePickerAction)
    case locationPicker(LocationPickerAction)
    case account(AccountAction)
    case settings(SettingsAction)
    case widget(WidgetAction)

    var category: MatomoUtils.EventCategory? {
        switch self {
        case .calendarView:
            return .calendarView
        case .calendarNavigation:
            return .calendarNavigation
        case .eventAction(let origin, let action):
            switch (origin, action) {
            case (.planning, .move):
                return nil
            case (.day, _):
                return .dayViewEventAction
            case (.multiDays, _):
                return .multiDaysViewEventAction
            case (.month, _):
                return .monthViewEventAction
            case (.planning, _):
                return .planningViewEventAction
            }
        case .calendarList:
            return .calendarList
        case .eventDetails:
            return .eventDetails
        case .eventQuickAction:
            return .eventQuickAction
        case .eventCreationForm:
            return .eventCreationForm
        case .eventEditForm:
            return .eventEditForm
        case .attendeePicker:
            return .attendeePicker
        case .locationPicker:
            return .locationPicker
        case .account:
            return .account
        case .settings:
            return .settings
        case .widget:
            return .widget
        }
    }

    var actionName: String {
        switch self {
        case .calendarView(let action):
            return action.rawValue
        case .calendarNavigation(let action):
            return action.rawValue
        case .eventAction(_, let action):
            return action.rawValue
        case .calendarList(let action):
            return action.rawValue
        case .eventDetails(let action):
            return action.rawValue
        case .eventQuickAction(let action):
            return action.rawValue
        case .eventCreationForm(let action), .eventEditForm(let action):
            return action.rawValue
        case .attendeePicker(let action):
            return action.rawValue
        case .locationPicker(let action):
            return action.rawValue
        case .account(let action):
            return action.rawValue
        case .settings(let action):
            return action.rawValue
        case .widget(let action):
            return action.rawValue
        }
    }

    public func track() {
        guard let category else {
            return
        }
        @InjectService var matomo: MatomoUtils
        matomo.track(eventWithCategory: category, name: actionName)
    }
}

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
