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

public extension MatomoUtils.EventCategory {
    static var calendarView: MatomoUtils.EventCategory {
        .init(displayName: "calendarView")
    }

    static var calendarNavigation: MatomoUtils.EventCategory {
        .init(displayName: "calendarNavigation")
    }

    static var dayViewEventAction: MatomoUtils.EventCategory {
        .init(displayName: "dayViewEventAction")
    }

    static var multiDaysViewEventAction: MatomoUtils.EventCategory {
        .init(displayName: "multiDaysViewEventAction")
    }

    static var monthViewEventAction: MatomoUtils.EventCategory {
        .init(displayName: "monthViewEventAction")
    }

    static var planningViewEventAction: MatomoUtils.EventCategory {
        .init(displayName: "planningViewEventAction")
    }

    static var calendarList: MatomoUtils.EventCategory {
        .init(displayName: "calendarList")
    }

    static var eventDetails: MatomoUtils.EventCategory {
        .init(displayName: "eventDetails")
    }

    static var eventQuickAction: MatomoUtils.EventCategory {
        .init(displayName: "eventQuickAction")
    }

    static var eventCreationForm: MatomoUtils.EventCategory {
        .init(displayName: "eventCreationForm")
    }

    static var eventEditForm: MatomoUtils.EventCategory {
        .init(displayName: "eventEditForm")
    }

    static var attendeePicker: MatomoUtils.EventCategory {
        .init(displayName: "attendeePicker")
    }

    static var locationPicker: MatomoUtils.EventCategory {
        .init(displayName: "locationPicker")
    }

    static var settings: MatomoUtils.EventCategory {
        .init(displayName: "settings")
    }

    static var widget: MatomoUtils.EventCategory {
        .init(displayName: "widget")
    }
}
