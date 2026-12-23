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
import CalendarCore
@testable import CalendarCoreUI
import Foundation
import MultiplatformCalendar
import Testing
#if canImport(UIKit)
import UIKit
import UniformTypeIdentifiers
#endif

@MainActor
final class FakeEventMover {
    struct MoveError: Error {}

    private(set) var changes = [EventMoveChange]()
    private(set) var maxConcurrentMoves = 0
    var failingMoves = Set<Int>()

    private var runningMoves = 0

    let result = EventMoveResult(
        previousSchedule: EventSchedule(
            isAllDay: false,
            startDate: Date(timeIntervalSince1970: 0),
            endDate: Date(timeIntervalSince1970: 3600)
        ),
        newSchedule: EventSchedule(
            isAllDay: false,
            startDate: Date(timeIntervalSince1970: 7200),
            endDate: Date(timeIntervalSince1970: 10800)
        )
    )

    func move(_ change: EventMoveChange) async throws -> EventMoveResult {
        let index = changes.count
        changes.append(change)
        runningMoves += 1
        maxConcurrentMoves = max(maxConcurrentMoves, runningMoves)
        defer { runningMoves -= 1 }

        try await Task.sleep(for: .milliseconds(10))
        guard !failingMoves.contains(index) else { throw MoveError() }
        return result
    }
}

@MainActor
struct EventInteractionModelTests {
    private let calendar = Foundation.Calendar.current

    @Test(arguments: [EventInteractionModel.ResizeEdge.start, .end])
    func resizeSavesOnlyTheDraggedBoundaryAndShowsItsMinutes(_ edge: EventInteractionModel.ResizeEdge) async {
        let event = makeSliceSummary(firstDay: edge == .start)
        let mover = FakeEventMover()
        let model = EventInteractionModel { change, _, _, _ in
            try await mover.move(change)
        }
        let start = edge == .start ? event.startDate.addingTimeInterval(-900) : event.startDate
        let end = edge == .end ? event.endDate.addingTimeInterval(900) : event.endDate

        model.beginResize(event, edge: edge)
        #expect(!model.isDragging)
        model.updateResize(by: edge == .start ? -1000 : 1000, calendar: calendar)
        #expect(model.gutterTime(in: calendar) == (edge == .start ? start : end))
        #expect(model.gridPlaceholder?.start == start)
        #expect(model.gridPlaceholder?.end == end)

        model.endResize(calendar: calendar)
        await model.moveTask?.value
        #expect(mover.changes == [.schedule(EventSchedule(isAllDay: false, startDate: start, endDate: end))])
        #expect(model.placeholder == nil)
    }

    @Test
    func resizeRejectsAllDayEventsAndClippedEdges() {
        let model = EventInteractionModel()
        #expect(!model.beginResize(makeAllDaySummary(), edge: .end))
        #expect(!model.beginResize(makeSliceSummary(), edge: .start))
        #expect(!model.beginResize(makeSliceSummary(firstDay: true), edge: .end))
        #expect(model.placeholder == nil)
    }

    @Test
    func resizeClampsToMidnightAndClearsWithoutSavingOnCancellation() {
        let event = makeSliceSummary()
        let model = EventInteractionModel()
        model.beginResize(event, edge: .end)
        model.updateResize(by: 86400, calendar: calendar)
        #expect(model.placeholder?.end == calendar.dateInterval(of: .day, for: event.displayStartDate)?.end)
        #expect(model.gutterTime(in: calendar) == nil)
        model.cancelDrag()
        #expect(model.placeholder == nil)
        #expect(model.moveTask == nil)
    }

    @Test
    func resizingCannotCrossTheOtherEdgeAndReturningToOriginDoesNotSave() {
        let event = makeSliceSummary(singleDay: true)
        let model = EventInteractionModel()
        model.beginResize(event, edge: .start)
        model.updateResize(by: 86400, calendar: calendar)
        #expect(model.placeholder?.start == event.endDate.addingTimeInterval(-900))
        model.updateResize(by: 0, calendar: calendar)
        model.endResize(calendar: calendar)
        #expect(model.moveTask == nil)
        #expect(model.placeholder == nil)
    }

    #if canImport(UIKit)
    @Test
    func creationPreviewMovesWithinASlotAndReleasesAtTheSnappedTime() throws {
        let model = EventInteractionModel()
        let day = calendar.startOfDay(for: .now)
        let start = day.addingTimeInterval(3600)
        let metrics = EventDragMetrics(timeline: .init(width: 100, pointsPerHour: 64))
        model.beginCreation(at: start)
        model.beginCreationPreview(at: CGPoint(x: 125, y: 200), columnX: 25)
        let preview = try #require(model.creationPreview)
        let placeholder = try #require(model.placeholder)
        #expect(model.gridPlaceholder == nil)
        #expect(preview.frame(for: placeholder, in: metrics)?.origin == CGPoint(x: 100, y: 200))

        preview.location = CGPoint(x: 139.5, y: 203)
        model.updateCreation(to: start, calendar: calendar)
        #expect(preview.frame(for: placeholder, in: metrics)?.origin == CGPoint(x: 114.5, y: 203))
        #expect(model.placeholder == placeholder)

        let target = start.addingTimeInterval(EventInteractionModel.snapInterval)
        model.updateCreation(to: target, calendar: calendar)
        model.endCreation()
        model.cancelDrag()
        #expect(model.creationPreview == nil)
        #expect(model.gridPlaceholder?.start == target)
        guard case .prefilled(let draft) = model.presentedForm else {
            Issue.record("Expected a prefilled event form")
            return
        }
        #expect(draft.startDate == target)
        #expect(draft.endDate == placeholder.end.addingTimeInterval(EventInteractionModel.snapInterval))
    }

    @Test(arguments: [true, false])
    func cancellingMonthCreationRemovesTheFloatingPreviewAndDayHighlight(sceneInterrupted: Bool) throws {
        let model = EventInteractionModel()
        let day = calendar.startOfDay(for: .now)
        let nextDay = try #require(calendar.date(byAdding: .day, value: 1, to: day))
        model.beginCreation(at: day, isAllDay: true)
        model.beginCreationPreview(at: CGPoint(x: 100, y: 200), columnX: 5)
        let preview = try #require(model.creationPreview)
        let metrics = EventDragMetrics(compactSize: CGSize(width: 48, height: 16))
        preview.location = CGPoint(x: 152, y: 205)
        model.updateCreation(to: nextDay, calendar: calendar)
        let placeholder = try #require(model.placeholder)
        #expect(preview.frame(for: placeholder, in: metrics) == CGRect(x: 128, y: 189, width: 48, height: 16))
        #expect(placeholder.start == nextDay)
        #expect(model.gridPlaceholder == nil)

        if sceneInterrupted {
            model.cancelDrag()
        } else {
            model.cancelCreation()
        }
        #expect(model.creationPreview == nil)
        #expect(model.placeholder == nil)
        #expect(model.presentedForm == nil)
    }

    @Test
    func dragFollowsTheGrabPointAndSwitchesToTheCardOutsideTheGrid() throws {
        let bounds = CGRect(x: 0, y: 0, width: 400, height: 800)
        let layer = UIView(frame: bounds)
        let grid = UIView(frame: CGRect(x: 50, y: 150, width: 350, height: 600))
        let allDay = UIView(frame: CGRect(x: 50, y: 120, width: 350, height: 30))
        layer.addSubview(grid)
        layer.addSubview(allDay)
        let model = EventInteractionModel()
        let surface = model.dragSurface
        surface.layer = layer
        surface.grid = grid
        surface.allDay = allDay
        let event = makeSliceSummary()
        let card = UIDragPreview(view: UIView(frame: bounds))
        let size = CGSize(width: 70, height: 95)
        let drag = EventDragSession(event: event, size: size, grabPoint: CGPoint(x: 15, y: 32), card: card)
        model.dragSession = drag
        drag.update(location: CGPoint(x: 100, y: 200), in: surface)
        defer { EventDragTracker.end() }

        let provider = drag.item.itemProvider
        #expect(provider.hasItemConformingToTypeIdentifier(UTType.infomaniakCalendarEvent.identifier))
        #expect(provider.hasItemConformingToTypeIdentifier(UTType.ics.identifier))
        #expect(provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier))

        let localPreview = try #require(drag.item.previewProvider)
        #expect(localPreview() == nil)
        #expect(drag.frame(in: .init()) == CGRect(x: 85, y: 168, width: 70, height: 95))
        let day = event.displayStartDate
        #expect(model.hover(day: day, proposedStart: day, area: .timeline, calendar: calendar))
        #expect(model.placeholder != nil)
        #expect(model.gridPlaceholder == nil)

        drag.update(location: CGPoint(x: 117.5, y: 203), in: surface)
        #expect(drag.frame(in: .init()) == CGRect(x: 102.5, y: 171, width: 70, height: 95))
        drag.update(location: CGPoint(x: 100, y: 130), in: surface)
        let metrics = EventDragMetrics(timeline: .init(width: 100, pointsPerHour: 64), compactSize: CGSize(width: 90, height: 20))
        #expect(drag.frame(in: metrics)?.size == metrics.compactSize)
        for point in [CGPoint(x: 100, y: 119), CGPoint(x: 10, y: 300), CGPoint(x: 100, y: 760)] {
            drag.update(location: point, in: surface)
            #expect(drag.frame(in: .init()) == nil)
            #expect(drag.item.previewProvider?() === card)
        }

        EventDragTracker.end()
        drag.update(location: CGPoint(x: 390, y: 170), in: surface)
        let returnedPreview = try #require(drag.item.previewProvider)
        #expect(returnedPreview() == nil)
        #expect(EventDragTracker.current == event)
    }

    @Test
    func resizingTheDraggedSliceKeepsItsRelativeGrabPointAcrossModes() throws {
        let layer = UIView(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        let surface = EventDragSurface()
        surface.layer = layer
        surface.grid = layer
        let drag = EventDragSession(
            event: makeSliceSummary(),
            size: CGSize(width: 100, height: 80),
            grabPoint: CGPoint(x: 25, y: 60),
            card: nil
        )
        drag.update(location: CGPoint(x: 150, y: 250), in: surface)
        defer { EventDragTracker.end() }

        for width: CGFloat in [320, 104, 44] {
            let metrics = EventDragMetrics(timeline: .init(width: width, pointsPerHour: 64))
            let frame = try #require(drag.frame(in: metrics))
            #expect(frame.size == CGSize(width: width, height: 189))
            #expect(frame.minX + width / 4 == 150)
            #expect(frame.minY + frame.height * 0.75 == 250)
        }
        let month = EventDragMetrics(compactSize: CGSize(width: 48, height: 16))
        #expect(drag.frame(in: month) == CGRect(x: 138, y: 238, width: 48, height: 16))
    }
    #endif

    @Test
    func timelineDropDayFollowsTheGrabbedSliceRatherThanTheEventStart() throws {
        let event = makeSliceSummary()
        let day = calendar.startOfDay(for: event.displayStartDate)
        let nextDay = try #require(calendar.date(byAdding: .day, value: 1, to: day))
        let model = EventInteractionModel()
        _ = EventDragTracker.begin(event)
        defer { EventDragTracker.end() }

        #expect(model.hover(day: day, proposedStart: day, area: .timeline, calendar: calendar))
        #expect(model.timelineDropDay == day)
        #expect(model.hover(day: nextDay, proposedStart: nextDay, area: .timeline, calendar: calendar))
        #expect(model.timelineDropDay == nextDay)
        #expect(try #require(model.placeholder).start < nextDay)

        model.cancelDrag()
        #expect(model.timelineDropDay == nil)
    }

    @Test
    func cancellingADragStopsEdgePagingAndRejectsLateHoverUpdates() {
        let event = makeSliceSummary()
        let day = event.displayStartDate
        let model = EventInteractionModel()
        _ = EventDragTracker.begin(event)
        defer { EventDragTracker.end() }
        #expect(model.hover(day: day, proposedStart: day, area: .timeline, calendar: calendar))
        #expect(model.keepMoveAlive())

        model.cancelDrag()

        #expect(!model.isMoving)
        #expect(model.placeholder == nil)
        #expect(!model.keepMoveAlive())
        #expect(!model.hover(day: day, proposedStart: day, area: .timeline, calendar: calendar))
    }

    @Test
    func cancellingADragAfterDropPreservesTheMoveUntilItFinishes() async throws {
        let mover = FakeEventMover()
        let model = EventInteractionModel { change, _, _, _ in
            try await mover.move(change)
        }
        let event = makeSliceSummary()
        let day = try #require(calendar.date(byAdding: .day, value: 1, to: event.displayStartDate))
        _ = EventDragTracker.begin(event)
        #expect(model.hover(day: day, proposedStart: day, area: .timeline, calendar: calendar))
        model.drop(calendar: calendar)

        model.cancelDrag()

        #expect(model.isCommittingMove)
        #expect(!model.isDragging)
        #expect(model.timelineDropDay == nil)
        #expect(model.placeholder != nil)
        await model.moveTask?.value
        #expect(mover.changes.count == 1)
        #expect(model.placeholder == nil)
    }

    @Test
    func draggingASliceMovesTheWholeOccurrenceWhereThePreviewShowsIt() throws {
        // Friday 22:00 to Saturday 03:00, dragged by its Saturday slice (00:00 to 03:00).
        let event = makeSliceSummary()
        let monday = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 18)))
        let proposedStart = try #require(calendar.date(bySettingHour: 10, minute: 0, second: 0, of: monday))
        let model = EventInteractionModel()
        _ = EventDragTracker.begin(event)
        defer { EventDragTracker.end() }

        #expect(model.hover(day: monday, proposedStart: proposedStart, area: .timeline, calendar: calendar))

        let placeholder = try #require(model.placeholder)
        #expect(placeholder.start == calendar.date(bySettingHour: 8, minute: 0, second: 0, of: monday))
        #expect(placeholder.end == calendar.date(bySettingHour: 13, minute: 0, second: 0, of: monday))
    }

    @Test
    func anAllDayPlaceholderKeepsItsNumberOfDaysAcrossDaylightSavingTime() throws {
        var zurich = Foundation.Calendar(identifier: .gregorian)
        zurich.timeZone = try #require(TimeZone(identifier: "Europe/Zurich"))
        // Daylight saving time starts on Sunday 29 March 2026, which lasts 23 hours.
        let sunday = try #require(zurich.date(from: DateComponents(year: 2026, month: 3, day: 29)))
        let monday = try #require(zurich.date(byAdding: .day, value: 1, to: sunday))
        let tuesday = try #require(zurich.date(byAdding: .day, value: 2, to: sunday))
        var placeholder = EventPlaceholder(creationWithColors: .preview, isAllDay: true, start: sunday, end: monday)

        placeholder.move(to: monday, calendar: zurich)

        #expect(placeholder.start == monday)
        #expect(placeholder.end == tuesday)
    }

    @Test
    func draggingAMultiDayEventByALaterDayKeepsTheGrabbedDayUnderTheFinger() throws {
        let event = makeAllDaySummary()
        let monday = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 18)))
        let tuesday = try #require(calendar.date(byAdding: .day, value: 1, to: monday))
        let wednesday = try #require(calendar.date(byAdding: .day, value: 2, to: monday))
        let model = EventInteractionModel()
        _ = EventDragTracker.begin(event)
        defer { EventDragTracker.end() }

        #expect(model.hover(day: tuesday, proposedStart: tuesday, area: .month, calendar: calendar))
        #expect(model.placeholder?.start == monday)

        #expect(model.hover(day: tuesday, proposedStart: tuesday, area: .month, calendar: calendar))
        #expect(model.placeholder?.start == monday)

        #expect(model.hover(day: wednesday, proposedStart: wednesday, area: .month, calendar: calendar))
        #expect(model.placeholder?.start == tuesday)
    }

    @Test
    func aMultiDayPlaceholderIsDisplayedOnEachOfItsDays() throws {
        let monday = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 18)))
        let days = try (-1 ... 3).map { try #require(calendar.date(byAdding: .day, value: $0, to: monday)) }
        let wednesday = days[3]
        let placeholder = EventPlaceholder(creationWithColors: .preview, isAllDay: true, start: monday, end: wednesday)

        #expect(days.map { placeholder.overlaps(day: $0, calendar: calendar) } == [false, true, true, true, false])
    }

    @Test
    func aFailedUndoDoesNotLeaveARedoThatMovesTheEventAgain() async throws {
        let mover = FakeEventMover()
        mover.failingMoves = [1]
        let undoManager = UndoManager()
        let model = try await makeModelWithCommittedMove(mover: mover, undoManager: undoManager)
        #expect(undoManager.canUndo)

        undoManager.undo()
        await model.moveTask?.value

        #expect(mover.changes.last == .schedule(mover.result.previousSchedule))
        #expect(!undoManager.canRedo)
    }

    @Test
    func undoAndRedoMoveToAbsoluteSchedules() async throws {
        let mover = FakeEventMover()
        let undoManager = UndoManager()
        let model = try await makeModelWithCommittedMove(mover: mover, undoManager: undoManager)

        undoManager.undo()
        await model.moveTask?.value
        undoManager.redo()
        await model.moveTask?.value

        #expect(mover.changes.dropFirst() == [
            .schedule(mover.result.previousSchedule),
            .schedule(mover.result.newSchedule)
        ])
        #expect(undoManager.canUndo)
    }

    @Test
    func undoAndRedoMovesRunOneAtATime() async throws {
        let mover = FakeEventMover()
        let undoManager = UndoManager()
        let model = try await makeModelWithCommittedMove(mover: mover, undoManager: undoManager)

        undoManager.undo()
        undoManager.redo()
        await model.moveTask?.value

        #expect(mover.maxConcurrentMoves == 1)
        #expect(mover.changes.last == .schedule(mover.result.newSchedule))
    }

    private func makeModelWithCommittedMove(mover: FakeEventMover,
                                            undoManager: UndoManager) async throws -> EventInteractionModel {
        let model = EventInteractionModel { change, _, _, _ in
            try await mover.move(change)
        }
        model.undoManager = undoManager
        let event = makeSliceSummary()
        let monday = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 18)))
        let proposedStart = try #require(calendar.date(bySettingHour: 10, minute: 0, second: 0, of: monday))
        _ = EventDragTracker.begin(event)
        #expect(model.hover(day: monday, proposedStart: proposedStart, area: .timeline, calendar: calendar))

        model.drop(calendar: calendar)
        await model.moveTask?.value

        return model
    }

    private func makeAllDaySummary() -> UIEventSummary {
        let start = LocalDateTime(year: 2027, month: 1, day: 18, hour: 0, minute: 0, second: 0, nanosecond: 0)
        let end = LocalDateTime(year: 2027, month: 1, day: 21, hour: 0, minute: 0, second: 0, nanosecond: 0)
        let lastDay = LocalDate(year: 2027, month: 1, day: 20)
        let summary = makeSummary(bounds: EventBoundsAllDay(start: start.date, endInclusive: lastDay))
        return UIEventSummary(eventDaySlice: EventDaySlice(
            event: summary,
            startDate: start.date,
            endDate: lastDay,
            displayStart: start,
            displayEnd: end,
            startPosition: DaySpanPosition(index: 0, count: 3)
        ))
    }

    private func makeSliceSummary(firstDay: Bool = false, singleDay: Bool = false) -> UIEventSummary {
        let start = LocalDateTime(year: 2027, month: 1, day: singleDay ? 16 : 15, hour: singleDay ? 1 : 22,
                                  minute: 0, second: 0, nanosecond: 0)
        let end = LocalDateTime(year: 2027, month: 1, day: 16, hour: 3, minute: 0, second: 0, nanosecond: 0)
        let midnight = LocalDateTime(year: 2027, month: 1, day: 16, hour: 0, minute: 0, second: 0, nanosecond: 0)
        let sliceStart = firstDay || singleDay ? start : midnight
        let sliceEnd = firstDay ? midnight : end
        let summary = makeSummary(bounds: EventBoundsFloating(start: start, end: end))
        return UIEventSummary(eventDaySlice: EventDaySlice(
            event: summary,
            startDate: sliceStart.date,
            endDate: firstDay ? start.date : end.date,
            displayStart: sliceStart,
            displayEnd: sliceEnd,
            startPosition: DaySpanPosition(index: firstDay || singleDay ? 0 : 1, count: singleDay ? 1 : 2)
        ))
    }

    private func makeSummary(bounds: EventBounds) -> EventSummary {
        let themedColor = ThemedColor(light: 0, dark: 0)
        let colors = EventColors(
            calendarSourceColor: 0,
            sourceColor: 0,
            containerColor: 0,
            onContainerColor: themedColor,
            containerVariantColor: 0,
            onContainerVariantColor: themedColor
        )
        return EventSummary(
            occurrenceId: OccurrenceId.Master(masterId: "event"),
            calendarId: "calendar",
            title: "Party",
            location: nil,
            status: .confirmed,
            colors: colors,
            timing: EventTiming(bounds: bounds, recurrenceRule: nil, rDates: [], exDates: []),
            hasAttendees: false,
            hasMeetRoom: false,
            hasPlace: false,
            isBookable: false,
            isRecurring: false,
            myStatus: nil,
            canEdit: true
        )
    }
}
