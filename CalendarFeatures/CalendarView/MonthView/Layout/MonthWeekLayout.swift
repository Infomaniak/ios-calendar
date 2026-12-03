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

import CalendarCoreUI
import Foundation
import MultiplatformCalendar

struct MonthEventSegment: Identifiable, Equatable {
    let id: String
    let event: UIEventSummary
    let startColumn: Int
    let span: Int
    let lane: Int

    var columns: Range<Int> {
        startColumn ..< startColumn + span
    }
}

struct MonthWeekLayout: Equatable {
    let segments: [MonthEventSegment]
    let columnCount: Int

    init(weekEvents: WeekEvents) {
        segments = weekEvents.segments.map { segment in
            let event = UIEventSummary(eventDaySlice: segment.slice)
            return MonthEventSegment(
                id: "\(segment.dayIndex)-\(event.occurrenceId)",
                event: event,
                startColumn: Int(segment.dayIndex),
                span: Int(segment.span),
                lane: Int(segment.lane)
            )
        }
        columnCount = weekEvents.days.count
    }

    /// - Parameters:
    ///   - laneCount: Lanes displayed in a column without hidden events.
    ///   - truncatedLaneCount: Lanes displayed above the hidden events indicator in a column with hidden events.
    func visibleSegments(laneCount: Int, truncatedLaneCount: Int) -> [MonthEventSegment] {
        let overflowingColumns = overflowingColumns(laneCount: laneCount, truncatedLaneCount: truncatedLaneCount)
        return segments.filter {
            isVisible($0, laneCount: laneCount, truncatedLaneCount: truncatedLaneCount, overflowingColumns: overflowingColumns)
        }
    }

    func columnsWithHiddenEvents(laneCount: Int, truncatedLaneCount: Int) -> [Bool] {
        let overflowingColumns = overflowingColumns(laneCount: laneCount, truncatedLaneCount: truncatedLaneCount)
        return (0 ..< columnCount).map { overflowingColumns.contains($0) }
    }

    private func overflowingColumns(laneCount: Int, truncatedLaneCount: Int) -> Set<Int> {
        let truncatedLaneCount = min(truncatedLaneCount, laneCount)
        var overflowingColumns = Set<Int>()
        for segment in segments where segment.lane >= laneCount {
            overflowingColumns.formUnion(segment.columns)
        }

        // Hiding a multi-day segment marks all its columns as overflowing, which can hide more segments.
        var didChange = true
        while didChange {
            didChange = false
            for segment in segments
                where !isVisible(segment, laneCount: laneCount, truncatedLaneCount: truncatedLaneCount,
                                 overflowingColumns: overflowingColumns)
                && !overflowingColumns.isSuperset(of: segment.columns) {
                overflowingColumns.formUnion(segment.columns)
                didChange = true
            }
        }

        return overflowingColumns
    }

    private func isVisible(
        _ segment: MonthEventSegment,
        laneCount: Int,
        truncatedLaneCount: Int,
        overflowingColumns: Set<Int>
    ) -> Bool {
        if segment.lane < min(truncatedLaneCount, laneCount) {
            return true
        }
        return segment.lane < laneCount && !segment.columns.contains { overflowingColumns.contains($0) }
    }
}
