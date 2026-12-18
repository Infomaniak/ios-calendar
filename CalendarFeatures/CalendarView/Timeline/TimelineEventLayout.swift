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

struct TimelineEventLayout {
    static let verticalSpacing: CGFloat = 1.5
    private static let minimumDuration: TimeInterval = 15 * 60

    /// Keep nearby titles side by side even at the smallest timeline scale.
    private static let titleDuration: TimeInterval = 20 * 3600 / TimelineViewConstants.PointsPerHour.minimum

    fileprivate struct ColumnBounds {
        let x: CGFloat
        let width: CGFloat
        let gap: CGFloat
    }

    fileprivate struct Column {
        let index: Int
        let count: Int
        var isNested = false

        var relativeStart: Double {
            Double(index) / Double(count)
        }

        var relativeRange: Range<Double> {
            relativeStart ..< Double(index + 1) / Double(count)
        }

        func bounds(width: CGFloat, spacing: CGFloat, indent: CGFloat) -> ColumnBounds {
            let slot = width / CGFloat(count)
            let gap = min(spacing, max(slot - 4, 0))
            let usableWidth = width - gap * CGFloat(count - 1)
            // Reserve the outer card's color bar once, before dividing the remaining width.
            let inset = isNested ? min(indent, usableWidth / CGFloat(2 * count)) : 0
            let columnWidth = (usableWidth - inset) / CGFloat(count)
            let x = inset + CGFloat(index) * (columnWidth + gap)
            return ColumnBounds(x: x, width: min(columnWidth, width - x), gap: gap)
        }
    }

    struct Placement: Identifiable {
        var id: String {
            event.id
        }

        let event: UIEventSummary
        fileprivate let start: TimeInterval
        fileprivate let end: TimeInterval
        fileprivate var nextStart: TimeInterval
        fileprivate var coveringStart: TimeInterval?
        fileprivate var column = Column(index: 0, count: 1)
        fileprivate var depth = 0
        fileprivate var rightNeighbor: Column?

        fileprivate var occupiedRange: Range<Double> {
            column.relativeStart ..< (rightNeighbor?.relativeStart ?? column.relativeRange.upperBound)
        }

        fileprivate var titleEnd: TimeInterval {
            min(start + titleDuration, end)
        }

        func visibleHeight(pointsPerHour: CGFloat) -> CGFloat? {
            guard let coveringStart else { return nil }
            return (coveringStart - start) / 3600 * pointsPerHour
        }

        func frame(
            width: CGFloat,
            pointsPerHour: CGFloat,
            spacing: CGFloat,
            indent: CGFloat
        ) -> CGRect {
            var availableWidth = width
            if let rightNeighbor {
                let neighbor = rightNeighbor.bounds(width: width, spacing: spacing, indent: indent)
                availableWidth = neighbor.x - neighbor.gap
            }
            let bounds = column.bounds(width: availableWidth, spacing: spacing, indent: indent)
            let extraDepth = column.isNested && column.index == 0 ? max(depth - 1, 0) : depth
            let leadingPadding = min(CGFloat(extraDepth) * indent, bounds.width / 2)

            let scale = pointsPerHour / 3600
            // Let short cards grow only into empty time, never past the next card or midnight.
            let available = (max(nextStart, end) - start) * scale
            let padding = min(verticalSpacing, available / 4)
            let height = min(preferredHeight(duration: end - start, pointsPerHour: pointsPerHour), available - 2 * padding)
            return CGRect(
                x: bounds.x + leadingPadding,
                y: start * scale + padding,
                width: bounds.width - leadingPadding,
                height: height
            )
        }
    }

    let placements: [Placement]

    static func preferredHeight(duration: TimeInterval, pointsPerHour: CGFloat) -> CGFloat {
        max(max(duration, minimumDuration) / 3600 * pointsPerHour - 2 * verticalSpacing, 16)
    }

    init(events: [UIEventSummary], day: DateInterval) {
        var placements = events.compactMap { event -> Placement? in
            let start = max(event.displayStartDate, day.start)
            let end = min(event.displayEndDate, day.end)
            let isInstant = event.displayStartDate == event.displayEndDate
            guard start < end || (isInstant && start == end && start < day.end) else { return nil }
            let offset = start.timeIntervalSince(day.start)
            // Instantaneous events still need a title slot.
            let bottom = isInstant ? min(offset + Self.minimumDuration, day.duration) : end.timeIntervalSince(day.start)
            return Placement(event: event, start: offset, end: bottom, nextStart: day.duration)
        }
        placements.sort {
            if $0.start != $1.start { return $0.start < $1.start }
            if $0.end != $1.end { return $0.end > $1.end }
            return $0.id < $1.id
        }

        let groups = Self.titleGroups(in: placements)
        Self.assignColumns(in: &placements, groups: groups)
        Self.assignDepths(in: &placements)
        Self.reserveOngoingColumns(in: &placements)
        Self.assignCoveringStarts(in: &placements)
        self.placements = placements
    }

    /// Only concurrent titles share width. A long event can span several independent groups.
    private static func titleGroups(in placements: [Placement]) -> [Range<Int>] {
        var groups = [Range<Int>]()
        var first = 0
        while first < placements.count {
            var upper = first + 1
            var titleEnd = placements[first].titleEnd
            while upper < placements.count, placements[upper].start < titleEnd {
                titleEnd = max(titleEnd, placements[upper].titleEnd)
                upper += 1
            }
            groups.append(first ..< upper)
            first = upper
        }
        return groups
    }

    private static func assignColumns(in placements: inout [Placement], groups: [Range<Int>]) {
        var columns = Array(repeating: 0, count: placements.count)
        var ongoing = [Int]()
        var fullWidthEnd: TimeInterval = 0

        for group in groups {
            // Column numbers belong to this group. Only the cards themselves can outlast it.
            var byTitleEnd = group.sorted { placements[$0].titleEnd > placements[$1].titleEnd }
            var columnCount = 0
            for index in group {
                let start = placements[index].start
                // Each title releases its column once, even if its card is still visible.
                if let previous = byTitleEnd.last, placements[previous].titleEnd <= start {
                    byTitleEnd.removeLast()
                    columns[index] = columns[previous]
                    placements[previous].nextStart = start
                } else {
                    columns[index] = columnCount
                    columnCount += 1
                }
                if group.upperBound < placements.count {
                    placements[index].nextStart = placements[group.upperBound].start
                }
            }

            let first = group.lowerBound
            ongoing.removeAll { placements[$0].end <= placements[first].start }
            let stacksFirst = canStackFirstCard(in: group, placements: placements)
            if stacksFirst {
                placements[first].nextStart = placements[first + 1].start
            }
            if group.count > 1 {
                let isNested = stacksFirst || placements[group.upperBound - 1].start < fullWidthEnd
                let order = columnOrder(count: columnCount, occupied: ongoing.map { placements[$0].column.relativeRange })
                for index in group.dropFirst(stacksFirst ? 1 : 0) {
                    let column = stacksFirst ? columns[index] : order[columns[index]]
                    placements[index].column = Column(index: column, count: columnCount, isNested: isNested)
                }
            }
            ongoing.append(contentsOf: group.filter { placements[$0].column.count > 1 })
            if placements[first].column.count == 1 {
                fullWidthEnd = max(fullWidthEnd, placements[first].end)
            }
        }
    }

    private static func canStackFirstCard(in group: Range<Int>, placements: [Placement]) -> Bool {
        guard group.count >= 3 else { return false }
        let first = placements[group.lowerBound]
        // A staggered title can overlap on the right if the next row reuses the
        // leading column after the first title, while its card is still running.
        return placements[group.lowerBound + 1].start - first.start >= minimumDuration
            && first.nextStart <= placements[group.upperBound - 1].start
            && first.nextStart < first.end
    }

    private static func assignDepths(in placements: inout [Placement]) {
        var activeEnds = [Double: [TimeInterval]]()
        for index in placements.indices {
            // Compacted columns from different groups can share a leading edge.
            let edge = placements[index].column.relativeStart
            while let end = activeEnds[edge]?.last, end <= placements[index].start {
                activeEnds[edge]?.removeLast()
            }
            placements[index].depth = activeEnds[edge]?.count ?? 0
            activeEnds[edge, default: []].append(placements[index].end)
        }
    }

    private static func columnOrder(count: Int, occupied: [Range<Double>]) -> [Int] {
        guard !occupied.isEmpty else { return Array(0 ..< count) }

        var free = [Int]()
        var stacked = [Int]()
        for index in 0 ..< count {
            let column = Column(index: index, count: count)
            if occupied.contains(where: { $0.overlaps(column.relativeRange) }) {
                stacked.append(index)
            } else {
                free.append(index)
            }
        }
        return free + stacked
    }

    private static func reserveOngoingColumns(in placements: inout [Placement]) {
        var unassigned = IndexSet(placements.indices.filter { placements[$0].column.count == 1 })
        guard !unassigned.isEmpty else { return }

        // Consider occupied columns from left to right, so each later full-width card
        // stops at the first active neighbor and only needs to be assigned once.
        let neighbors = placements.indices.filter { placements[$0].column.index > 0 }.sorted {
            placements[$0].column.relativeStart < placements[$1].column.relativeStart
        }
        for index in neighbors {
            while let next = unassigned.integerGreaterThan(index), placements[next].start < placements[index].end {
                placements[next].rightNeighbor = placements[index].column
                unassigned.remove(next)
            }
        }
    }

    private static func assignCoveringStarts(in placements: inout [Placement]) {
        for index in placements.indices where placements[index].nextStart < placements[index].end {
            let range = placements[index].occupiedRange
            for later in (index + 1) ..< placements.count {
                guard placements[later].start < placements[index].end else { break }
                if range.overlaps(placements[later].occupiedRange) {
                    placements[index].coveringStart = placements[later].start
                    break
                }
            }
        }
    }
}
