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

@testable import CalendarCalendarView
@testable import CalendarCoreUI
import Foundation
import Testing

struct TimelineEventLayoutTests {
    private let day = DateInterval(start: Date(timeIntervalSince1970: 0), duration: 24 * 3600)

    @Test func stableOrderForTiesAndChainedOverlaps() {
        let events = [
            event("b", 9, 10), event("a", 9, 10), event("long", 9, 12),
            event("later", 9.25, 11), event("last", 9.5, 13)
        ]
        let forward = TimelineEventLayout(events: events, day: day).placements
        let reversed = TimelineEventLayout(events: events.reversed(), day: day).placements

        #expect(forward.map(\.id) == ["long", "a", "b", "later", "last"])
        #expect(forward.map(\.id) == reversed.map(\.id))
        #expect(forward.map { frame($0) } == reversed.map { frame($0) })
        let titles = forward.prefix(4).map { frame($0) }
        for (left, right) in zip(titles, titles.dropFirst()) {
            #expect(left.maxX < right.minX)
        }
    }

    @Test func nestedEventsProtectTitlesAndReuseAnIndent() {
        let events = [event("outer", 9, 13), event("inner", 10, 11), event("next", 11, 12)]
        let placements = TimelineEventLayout(events: events, day: day).placements
        let outer = frame(placements[0])
        let inner = frame(placements[1])
        let next = frame(placements[2])

        #expect(outer.width == 60)
        #expect(placements[0].visibleHeight(pointsPerHour: 64) == inner.minY - outer.minY)
        #expect(outer.maxY > next.maxY)
        #expect(inner.minX > outer.minX)
        #expect(inner.maxX == outer.maxX)
        #expect(inner.minX == next.minX)
        #expect(inner.maxY < next.minY)
    }

    @Test(arguments: [42, 105, 310])
    func indentsOnlyOverlappingColorBarsAfterColumnsAreCompacted(width: CGFloat) {
        let events = [
            event("long", 9, 11), event("short", 9, 10),
            event("blue", 13.5, 16.75), event("green", 14.25, 17.5), event("red", 14.5, 17.75),
            event("pink", 17.5, 20.5), event("evening", 19.5, 21)
        ]
        let layout = TimelineEventLayout(events: events, day: day)
        let frames = layout.placements.map { frame($0, width: width) }

        #expect(frames[3].minX == frames[2].minX + 6)
        #expect(frames[3].width == frames[4].width)
        #expect(frames[3].width == (width - 6 - 2) / 2)
        #expect(frames[4].minX - frames[3].maxX == 2)
        #expect(frames[4].maxX == width)
        #expect(frames[5].minX == 0)
        #expect(frames[5].maxX == frames[3].maxX)
        #expect(!frames[5].intersects(frames[4]))
        #expect(frames[6].minX == frames[5].minX + 6)
        #expect(frames[6].maxX == width)
    }

    @Test func nestedPaddingStopsAtHalfTheColumnWidth() {
        let events = [
            event("outer", 8, 14), event("middle", 9, 13), event("nested", 10, 12),
            event("inner", 11, 12), event("right", 11, 12)
        ]
        let frames = TimelineEventLayout(events: events, day: day).placements.map { frame($0, width: 42) }

        #expect(frames[3].width == frames[4].width / 2)
        #expect(frames[3].maxX + 2 == frames[4].minX)
        #expect(frames[4].width == 17)
    }

    @Test func reclaimsSpaceAsRightColumnsEnd() {
        let events = [
            event("first", 9, 10), event("middle", 9.1, 11), event("last", 9.2, 12),
            event("a", 10, 11), event("b", 11, 12), event("c", 12, 13)
        ]
        let layout = TimelineEventLayout(events: events.reversed(), day: day)
        for scale: CGFloat in [48, 64, 112] {
            let frames = layout.placements.map { frame($0, width: 64, scale: scale) }
            #expect(frames[3].maxX == frames[1].minX - 2)
            #expect(frames[4].maxX == frames[2].minX - 2)
            #expect(frames[5].width == 64)
        }
    }

    @Test func laterPeakDoesNotReserveEmptyMorningColumns() {
        let events = [
            event("a", 9.5, 10.5), event("b", 9.5, 10.5),
            event("bridge", 10, 12.5), event("d", 10, 11),
            event("e", 12.25, 13), event("f", 12.25, 13),
            event("g", 12.5, 14), event("h", 12.5, 14)
        ]
        let frames = TimelineEventLayout(events: events, day: day).placements.map { frame($0) }
        #expect(frames[0].width == 29)
        #expect(frames[1].maxX == 60)
        #expect(frames[2].width > frames[6].width)
        #expect(max(frames[2].maxX, frames[3].maxX) == 60)
    }

    @Test(arguments: [42, 105, 310])
    func staggeredCardsStackBehindTheNextPairAndLeaveTheLeadingColumnReusable(width: CGFloat) {
        let earlier = [event("long", 7.5, 8.5), event("short", 7.5, 8.25)]
        let staggered = [
            event("base", 9.5, 10.5), event("right", 9.75, 10.75),
            event("left", 10, 12.5), event("next", 12.25, 13.25)
        ]
        let layout = TimelineEventLayout(events: (earlier + staggered).reversed(), day: day)
        let cards = layout.placements.dropFirst(earlier.count)
        let isolated = TimelineEventLayout(events: staggered, day: day).placements

        for scale: CGFloat in [48, 64, 112] {
            let frames = cards.map { frame($0, width: width, scale: scale) }
            #expect(frames == isolated.map { frame($0, width: width, scale: scale) })
            #expect(frames[0].width == width)
            #expect(frames[0].intersects(frames[1]))
            #expect(frames[0].intersects(frames[2]))
            #expect(frames[2].minX == 6)
            #expect(frames[2].width == frames[1].width)
            #expect(frames[2].maxX + 2 == frames[1].minX)
            #expect(frames[1].maxX == width)
            #expect(frames[3].minX == frames[2].minX + 6)
            #expect(frames[3].maxX == width)
            #expect(frames[3].intersects(frames[2]))
            #expect(isolated[0].visibleHeight(pointsPerHour: scale) == frames[1].minY - frames[0].minY)
        }
    }

    @Test func closeStartsStaySideBySideEvenWhenALaterTitleReusesTheFirstColumn() {
        let events = [event("a", 9, 10), event("b", 9.1, 10.25), event("c", 9.5, 10.5)]
        let frames = TimelineEventLayout(events: events, day: day).placements.map { frame($0) }
        #expect(frames[0].maxX < frames[1].minX)
        #expect(frames[2].maxX == frames[0].maxX)
    }

    @Test func pinchKeepsTheSameHourUnderTheFingersAndClampsAtDayEdges() {
        let initial = TimelineGeometry(pointsPerHour: 64, hours: 24, visibleHeight: 600)
        let anchor: CGFloat = 300
        let start = initial.contentHeight / 2 - anchor
        let zoom = initial.zoomed(by: 2, at: anchor, scrollOffset: start)
        #expect(zoom.scrollOffset + anchor == zoom.geometry.contentHeight / 2)

        let top = initial.zoomed(by: 0.5, at: anchor, scrollOffset: 0)
        #expect(top.scrollOffset == 0)
        let bottom = initial.zoomed(by: 0.5, at: anchor, scrollOffset: initial.contentHeight - initial.visibleHeight)
        #expect(bottom.scrollOffset == bottom.geometry.contentHeight - initial.visibleHeight)
    }

    @Test func shortConsecutiveEventsAndSeparateGroupsUseFullWidth() {
        let events = [event("a", 8, 9), event("b", 8, 9), event("c", 9, 9.05), event("d", 9.05, 10)]
        let frames = TimelineEventLayout(events: events, day: day).placements.map { frame($0, scale: 48) }
        #expect(frames[0].maxX < frames[1].minX)
        #expect(frames[2].width == 60)
        #expect(frames[2].height > 0)
        #expect(frames[2].maxY < frames[3].minY)
        #expect(frames[3].width == 60)
    }

    @Test func freeColumnIsPreferredToCoveringAnOngoingEvent() {
        let events = [
            event("long", 9, 12), event("short", 9.05, 9.25),
            event("later", 9.5, 10), event("simultaneous", 9.5, 11)
        ]
        let frames = TimelineEventLayout(events: events, day: day).placements.map { frame($0) }
        #expect(frames[2].minX == frames[1].minX)
        #expect(frames[2].width == frames[1].width)
        #expect(frames[3].minX > frames[0].minX)
        #expect(frames[3].maxX <= frames[2].minX)
    }

    @Test func zoomOnlyChangesVerticalGeometry() {
        let events = [event("a", 9, 10), event("b", 9.3, 11), event("c", 10, 12)]
        let layout = TimelineEventLayout(events: events, day: day)
        for placement in layout.placements {
            let initial = frame(placement, scale: 48)
            for scale: CGFloat in [51.9, 52.1, 64, 96, 112] {
                let zoomed = frame(placement, scale: scale)
                #expect(zoomed.minX == initial.minX)
                #expect(zoomed.width == initial.width)
                let hours = placement.event.displayStartDate.timeIntervalSince(day.start) / 3600
                #expect(abs(zoomed.minY - initial.minY - hours * (scale - 48)) < 0.0001)
            }
        }
    }

    @Test(arguments: [23, 24, 25])
    func clipsToActualDayAndSkipsOutsideEvents(hours: Int) {
        let end = Double(hours)
        let interval = DateInterval(start: day.start, duration: end * 3600)
        let events = [
            event("before", -2, 0), event("early", -1, 1), event("instant", 12, 12),
            event("late", end - 0.01, end + 1), event("after", end, end + 1)
        ]
        let placements = TimelineEventLayout(events: events, day: interval).placements
        #expect(placements.map(\.id) == ["early", "instant", "late"])
        let frames = placements.map { frame($0) }
        #expect(frames[0].minY >= 0 && frames[0].maxY <= 64)
        #expect(frames[1].height > 0)
        #expect(frames[2].minY >= (end - 0.01) * 64)
        #expect(frames[2].height > 0 && frames[2].maxY <= end * 64)
    }

    @Test func hundredsOfSimultaneousEventsStayInsideANarrowDay() {
        let events = (0 ..< 500).map { event(String($0), 14, 15) }
        let layout = TimelineEventLayout(events: events, day: day)
        let frames = layout.placements.map { frame($0, width: 37) }
        #expect(frames.count == events.count)
        #expect(Set(frames.map(\.minX)).count == events.count)
        #expect(frames.allSatisfy {
            !$0.isEmpty && $0.minY >= 14 * 64 && $0.maxY <= 15 * 64 && $0.minX >= 0 && $0.maxX <= 37
        })
    }

    private func frame(_ placement: TimelineEventLayout.Placement, width: CGFloat = 60, scale: CGFloat = 64) -> CGRect {
        placement.frame(width: width, pointsPerHour: scale, spacing: 2, indent: 6)
    }

    private func event(_ id: String, _ start: Double, _ end: Double) -> UIEventSummary {
        UIEventSummary(details: UIEventDetails(
            id: id,
            occurrenceId: id,
            title: id,
            startDate: day.start.addingTimeInterval(start * 3600),
            endDate: day.start.addingTimeInterval(end * 3600),
            status: .confirmed,
            calendarId: "0",
            accountId: 0,
            attendees: [],
            colors: .preview,
            timing: .preview,
            canEdit: true
        ))
    }
}
