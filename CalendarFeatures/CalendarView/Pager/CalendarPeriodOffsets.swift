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

enum CalendarPeriodOffsets {
    static let pager = -30 ..< 31
    static let pagerRecenterMargin = 10

    static let planningDays = -60 ..< 61
    static let planningRecenterMargin = 15

    static let pickerMonths = -60 ..< 61
    static let pickerRecenterMargin = 12
}
