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
import CalendarEventFormView
import CalendarResources
import Foundation
import InfomaniakDI
import MultiplatformCalendar
import Observation
import OSLog

enum EventDropArea {
    case timeline
    case allDayBar
    case month
}

struct PendingEventMove: Identifiable {
    var id: String {
        event.id
    }

    let event: UIEventSummary
    let change: EventMoveChange
}

struct PendingEventReply: Identifiable {
    var id: String {
        event.id
    }

    let event: UIEventSummary
    let status: UIParticipationStatus
}

struct EventInteractionAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

/// Drop targets only get the dragged payload when the drop is performed: remember the dragged event when the drag begins.
@MainActor
enum EventDragTracker {
    private(set) static var current: UIEventSummary?

    static func begin(_ event: UIEventSummary) -> EventTransferItem {
        current = event
        return EventTransferItem(event: event)
    }

    static func end() {
        current = nil
    }
}

@MainActor
@Observable
final class EventInteractionModel {
    typealias EventMover = @Sendable (EventMoveChange, String, RecurrenceScope, Foundation.Calendar) async throws
        -> EventMoveResult

    static let snapInterval: TimeInterval = 15 * 60

    enum ResizeEdge {
        case start
        case end
    }

    private static let hoverExitDelay = Duration.milliseconds(120)

    private(set) var placeholder: EventPlaceholder?
    private struct MoveSession {
        let event: UIEventSummary
        var resizeEdge: ResizeEdge?
        var timelineDay: Date?
        var grabOffset: TimeInterval?
        var grabDayOffset: Int?
    }

    private var moveSession: MoveSession?
    private(set) var isCommittingMove = false

    var presentedForm: EditionMode?

    var pendingMove: PendingEventMove?
    var pendingDeletion: UIEventSummary?
    var pendingReply: PendingEventReply?
    var alert: EventInteractionAlert?

    private var writableCalendars = [UICalendar]()

    @ObservationIgnored var undoManager: UndoManager?
    #if canImport(UIKit)
    @ObservationIgnored let dragSurface = EventDragSurface()
    weak var dragSession: EventDragSession?
    private(set) var creationPreview: EventCreationPreview?
    #endif

    @ObservationIgnored private let moveEvent: EventMover
    @ObservationIgnored private(set) var moveTask: Task<Void, Never>?

    @ObservationIgnored private var hoverExitTask: Task<Void, Never>?

    var movingOccurrenceId: String? {
        return moveSession?.event.occurrenceId
    }

    var isMovingAllDayEvent: Bool {
        return moveSession?.event.isAllDay == true
    }

    var timelineDropDay: Date? {
        return isDragging ? moveSession?.timelineDay : nil
    }

    var isMoving: Bool {
        return moveSession != nil
    }

    var isDragging: Bool {
        return isMoving && !isResizing && !isCommittingMove
    }

    var isResizing: Bool {
        return moveSession?.resizeEdge != nil
    }

    var resizingEventId: String? {
        guard isResizing, !isCommittingMove else { return nil }
        return moveSession?.event.id
    }

    var activeTime: Date? {
        return moveSession?.resizeEdge == .end ? placeholder?.end : placeholder?.start
    }

    var gridPlaceholder: EventPlaceholder? {
        #if canImport(UIKit)
        if creationPreview != nil, placeholder?.kind == .creation {
            return nil
        }
        if dragSession != nil, !isCommittingMove, placeholder?.kind == .move {
            return nil
        }
        #endif
        return placeholder
    }

    init(moveEvent: @escaping EventMover = { change, occurrenceId, scope, calendar in
        try await MoveEventUseCase().execute(occurrenceId: occurrenceId, change: change, scope: scope, calendar: calendar)
    }) {
        self.moveEvent = moveEvent
    }

    func observeWritableCalendars() async {
        @InjectService var calendarSDK: CalendarCoreGraph
        for await sections in calendarSDK.calendarManager.observeCalendars() {
            writableCalendars = sections
                .flatMap { $0.calendars }
                .map { UICalendar(calendar: $0) }
                .filter { $0.accessLevel.canWrite }
        }
    }

    // MARK: - Creation

    #if canImport(UIKit)
    func beginCreationPreview(at location: CGPoint, columnX: CGFloat) {
        guard placeholder?.kind == .creation else { return }
        creationPreview = EventCreationPreview(location: location, columnX: columnX)
    }
    #endif

    func beginCreation(at start: Date, isAllDay: Bool = false) {
        guard !isMoving else {
            return
        }

        let end = isAllDay ? start : start.addingTimeInterval(UserDefaults.shared.defaultEventDuration.timeInterval)
        placeholder = EventPlaceholder(
            creationWithColors: UIEventColor(customSource: getDefaultWritableCalendar()?.sourceColorArgb),
            isAllDay: isAllDay,
            start: start,
            end: end
        )
    }

    func updateCreation(to start: Date, calendar: Foundation.Calendar) {
        guard let placeholder, placeholder.kind == .creation, placeholder.start != start else { return }
        self.placeholder?.move(to: start, calendar: calendar)
    }

    func endCreation() {
        guard let placeholder, placeholder.kind == .creation else {
            return
        }

        #if canImport(UIKit)
        creationPreview = nil
        #endif
        let draft = EventDraft(
            calendarId: getDefaultWritableCalendar()?.id,
            allDay: placeholder.isAllDay,
            startDate: placeholder.start,
            endDate: placeholder.end
        )
        presentedForm = .prefilled(draft: draft)
    }

    func cancelCreation() {
        guard placeholder?.kind == .creation else { return }
        #if canImport(UIKit)
        creationPreview = nil
        #endif
        placeholder = nil
    }

    // MARK: - Resize

    @discardableResult
    func beginResize(_ event: UIEventSummary, edge: ResizeEdge) -> Bool {
        guard event.canEdit, !event.isAllDay, !isMoving, placeholder == nil else { return false }
        guard edge == .start ? event.displayStartDate == event.startDate : event.displayEndDate == event.endDate else {
            return false
        }
        hoverExitTask?.cancel()
        moveSession = MoveSession(event: event, resizeEdge: edge)
        placeholder = EventPlaceholder(moving: event, isAllDay: false, start: event.startDate, end: event.endDate)
        return true
    }

    func updateResize(by delta: TimeInterval, calendar: Foundation.Calendar) {
        guard let session = moveSession, let edge = session.resizeEdge, !isCommittingMove,
              let day = calendar.dateInterval(of: .day, for: session.event.displayStartDate),
              var placeholder else { return }

        let event = session.event
        let original = edge == .start ? event.startDate : event.endDate
        let elapsed = original.timeIntervalSince(day.start) + delta
        // A tap or a return to the grab point must preserve off-grid times.
        let snapped = abs(delta) < Self.snapInterval / 2
            ? original
            : day.start.addingTimeInterval((elapsed / Self.snapInterval).rounded() * Self.snapInterval)
        switch edge {
        case .start:
            let latest = min(day.end, event.endDate).addingTimeInterval(-Self.snapInterval)
            placeholder.start = min(max(snapped, day.start), max(latest, event.startDate))
        case .end:
            let earliest = max(day.start, event.startDate).addingTimeInterval(Self.snapInterval)
            placeholder.end = max(min(snapped, day.end), min(earliest, event.endDate))
        }
        if self.placeholder != placeholder {
            self.placeholder = placeholder
        }
    }

    func endResize(calendar: Foundation.Calendar) {
        guard let session = moveSession, session.resizeEdge != nil, !isCommittingMove, let placeholder else { return }
        let event = session.event
        guard placeholder.start != event.startDate || placeholder.end != event.endDate else {
            clearMove()
            return
        }
        let schedule = EventSchedule(isAllDay: false, startDate: placeholder.start, endDate: placeholder.end)
        finishMove(event: event, change: .schedule(schedule), calendar: calendar)
    }

    // MARK: - Move

    func hover(day: Date, proposedStart: Date, area: EventDropArea, calendar: Foundation.Calendar) -> Bool {
        guard let event = EventDragTracker.current, event.canEdit, !isCommittingMove, event.isAllDay || area != .allDayBar else {
            return false
        }

        hoverExitTask?.cancel()
        if movingOccurrenceId != event.occurrenceId {
            cancelCreation()
            moveSession = MoveSession(event: event)
        }
        let timelineDay = area == .timeline ? day : nil
        if moveSession?.timelineDay != timelineDay {
            moveSession?.timelineDay = timelineDay
        }

        let movedPlaceholder: EventPlaceholder
        if area == .timeline && event.isAllDay {
            let start = Self.snappedStart(proposedStart, in: day, calendar: calendar)
            movedPlaceholder = EventPlaceholder(
                moving: event,
                isAllDay: false,
                start: start,
                end: start.addingTimeInterval(UserDefaults.shared.defaultEventDuration.timeInterval)
            )
        } else if area == .timeline {
            if moveSession?.grabOffset == nil {
                let isSourceDay = calendar.isDate(event.displayStartDate, inSameDayAs: day)
                let offset = proposedStart.timeIntervalSince(event.displayStartDate)
                moveSession?.grabOffset = isSourceDay ? min(
                    max(offset, 0),
                    event.displayEndDate.timeIntervalSince(event.displayStartDate)
                ) : 0
            }
            let sliceStart = Self.snappedStart(
                proposedStart.addingTimeInterval(-(moveSession?.grabOffset ?? 0)),
                in: day,
                calendar: calendar
            )
            let start = sliceStart.addingTimeInterval(-event.displayStartDate.timeIntervalSince(event.startDate))
            movedPlaceholder = EventPlaceholder(moving: event, to: start, calendar: calendar)
        } else {
            let hoveredDayOffset = calendar.numberOfDays(from: event.displayStartDate, to: day)
            if moveSession?.grabDayOffset == nil {
                let isSourceDay = calendar.startOfDay(for: day) >= calendar.startOfDay(for: event.displayStartDate)
                    && calendar.startOfDay(for: day) < event.displayEndDate
                moveSession?.grabDayOffset = isSourceDay ? hoveredDayOffset : 0
            }
            let start = EventMoveOffset(days: hoveredDayOffset - (moveSession?.grabDayOffset ?? 0))
                .apply(to: event.startDate, calendar: calendar)
            movedPlaceholder = EventPlaceholder(moving: event, to: start, calendar: calendar)
        }

        if placeholder != movedPlaceholder {
            placeholder = movedPlaceholder
        }

        return true
    }

    func keepMoveAlive() -> Bool {
        guard isDragging else {
            return false
        }

        hoverExitTask?.cancel()
        return true
    }

    func hoverExited() {
        guard !isCommittingMove else { return }

        hoverExitTask?.cancel()
        hoverExitTask = Task { [weak self] in
            guard await (try? Task.sleep(for: Self.hoverExitDelay)) != nil else { return }
            self?.clearMove()
        }
    }

    func cancelDrag() {
        EventDragTracker.end()
        guard !isCommittingMove else { return }
        #if canImport(UIKit)
        if creationPreview != nil {
            cancelCreation()
        }
        #endif
        clearMove()
    }

    func drop(calendar: Foundation.Calendar) {
        let event = EventDragTracker.current
        EventDragTracker.end()
        guard !isCommittingMove else { return }
        guard let event, event.canEdit, let placeholder, case .move = placeholder.kind,
              let change = moveChange(of: event, to: placeholder, calendar: calendar)
        else {
            clearMove()
            return
        }

        finishMove(event: event, change: change, calendar: calendar)
    }

    private func finishMove(event: UIEventSummary, change: EventMoveChange, calendar: Foundation.Calendar) {
        hoverExitTask?.cancel()
        isCommittingMove = true
        if event.isRecurring {
            pendingMove = PendingEventMove(event: event, change: change)
        } else {
            commitMove(event: event, change: change, scope: .thisOccurrence, calendar: calendar)
        }
    }

    func commitMove(_ pendingMove: PendingEventMove, scope: RecurrenceScope, calendar: Foundation.Calendar) {
        commitMove(event: pendingMove.event, change: pendingMove.change, scope: scope, calendar: calendar)
    }

    func cancelPendingMove() {
        pendingMove = nil
        clearMove()
    }

    private func commitMove(
        event: UIEventSummary,
        change: EventMoveChange,
        scope: RecurrenceScope,
        calendar: Foundation.Calendar
    ) {
        pendingMove = nil
        enqueueMove { [self] in
            do {
                let result = try await moveEvent(change, event.occurrenceId, scope, calendar)
                if !event.isRecurring {
                    registerUndo(
                        occurrenceId: event.occurrenceId,
                        schedule: result.previousSchedule,
                        redo: result.newSchedule,
                        calendar: calendar
                    )
                }
            } catch {
                Logger.view.error("Failed to move event: \(error.localizedDescription)")
                alert = EventInteractionAlert(
                    title: CalendarResourcesStrings.moveEventErrorTitle,
                    message: error.localizedDescription
                )
            }

            clearMove()
        }
    }

    /// Registers moving back to `schedule` as the undo action, and moving to `redo` as the action that reverts it.
    private func registerUndo(
        occurrenceId: String,
        schedule: EventSchedule,
        redo: EventSchedule,
        calendar: Foundation.Calendar
    ) {
        undoManager?.registerUndo(withTarget: self) { model in
            model.registerUndo(occurrenceId: occurrenceId, schedule: redo, redo: schedule, calendar: calendar)
            model.move(occurrenceId: occurrenceId, to: schedule, calendar: calendar)
        }
    }

    private func move(occurrenceId: String, to schedule: EventSchedule, calendar: Foundation.Calendar) {
        enqueueMove { [self] in
            do {
                _ = try await moveEvent(.schedule(schedule), occurrenceId, .thisOccurrence, calendar)
            } catch {
                Logger.view.error("Failed to undo event move: \(error.localizedDescription)")
                undoManager?.removeAllActions(withTarget: self)
                alert = EventInteractionAlert(
                    title: CalendarResourcesStrings.moveEventErrorTitle,
                    message: error.localizedDescription
                )
            }
        }
    }

    private func enqueueMove(_ operation: @escaping @MainActor () async -> Void) {
        let previousTask = moveTask
        moveTask = Task {
            await previousTask?.value
            await operation()
        }
    }

    private func clearMove() {
        hoverExitTask?.cancel()
        isCommittingMove = false
        moveSession = nil
        if case .move = placeholder?.kind {
            placeholder = nil
        }
    }

    /// Snaps `date` to a `snapInterval` slot of `day`, leaving at least one slot before the end of the day.
    static func snappedStart(
        _ date: Date,
        in day: Date,
        rule: FloatingPointRoundingRule = .toNearestOrAwayFromZero,
        calendar: Foundation.Calendar
    ) -> Date {
        let startOfDay = calendar.startOfDay(for: day)
        let startOfNextDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay
        let elapsed = (date.timeIntervalSince(startOfDay) / Self.snapInterval).rounded(rule) * Self.snapInterval
        let latestStart = startOfNextDay.timeIntervalSince(startOfDay) - Self.snapInterval
        return startOfDay.addingTimeInterval(min(max(elapsed, 0), latestStart))
    }

    private func moveChange(
        of event: UIEventSummary,
        to placeholder: EventPlaceholder,
        calendar: Foundation.Calendar
    ) -> EventMoveChange? {
        guard event.isAllDay == placeholder.isAllDay else {
            return .schedule(EventSchedule(
                isAllDay: placeholder.isAllDay,
                startDate: placeholder.start,
                endDate: placeholder.end
            ))
        }

        let offset: EventMoveOffset
        if event.isAllDay {
            offset = EventMoveOffset(days: calendar.numberOfDays(from: event.startDate, to: placeholder.start))
        } else {
            offset = EventMoveOffset(from: event.startDate, to: placeholder.start, calendar: calendar)
        }
        return offset.isZero ? nil : .offset(offset)
    }

    // MARK: - Menu actions

    func edit(_ event: UIEventSummary, calendarAccounts: [CalendarAccount.ID: CalendarAccount]) {
        perform(errorTitle: CalendarResourcesStrings.editEventTitle, logMessage: "Failed to load event edit data") { [self] in
            @InjectService var calendarSDK: CalendarCoreGraph
            let (occurrence, editData) = try await calendarSDK.calendarManager
                .getOccurrenceAndEditData(occurrenceId: event.occurrenceId)
            let email = calendarAccounts[Int(occurrence.accountIdValue)]?.user.email
            presentedForm = .editDraft(
                draft: EventDraft(event: occurrence, editData: editData),
                editingEvent: UIEventDetails(event: occurrence, userEmail: email)
            )
        }
    }

    func duplicate(_ event: UIEventSummary) {
        let calendarId = event.canEdit ? nil : getDefaultWritableCalendar()?.id
        perform(errorTitle: CalendarResourcesStrings.createEventTitle, logMessage: "Failed to duplicate event") {
            try await DuplicateEventUseCase().execute(occurrenceId: event.occurrenceId, calendarId: calendarId)
        }
    }

    func delete(_ event: UIEventSummary, scope: RecurrenceScope) {
        pendingDeletion = nil
        perform(errorTitle: CalendarResourcesStrings.deleteEventErrorTitle, logMessage: "Failed to delete event") {
            try await DeleteEventUseCase().execute(occurrenceId: event.occurrenceId, scope: scope)
        }
    }

    func reply(_ status: UIParticipationStatus, to event: UIEventSummary) {
        if event.isRecurring {
            pendingReply = PendingEventReply(event: event, status: status)
        } else {
            reply(status, to: event, scope: .thisOccurrence)
        }
    }

    func reply(_ status: UIParticipationStatus, to event: UIEventSummary, scope: RecurrenceScope) {
        pendingReply = nil
        guard let reply = status.reply else { return }

        perform(
            errorTitle: CalendarResourcesStrings.replyEventErrorTitle,
            logMessage: "Failed to update participation status"
        ) {
            try await UpdateParticipationStatusUseCase().execute(reply: reply, occurrenceId: event.occurrenceId, scope: scope)
        }
    }

    // MARK: - Utils

    private func perform(
        errorTitle: String,
        logMessage: StaticString,
        _ operation: @escaping @MainActor () async throws -> Void
    ) {
        Task {
            do {
                try await operation()
            } catch {
                Logger.view.error("\(logMessage, privacy: .public): \(error.localizedDescription)")
                alert = EventInteractionAlert(title: errorTitle, message: error.localizedDescription)
            }
        }
    }

    private func getDefaultWritableCalendar() -> UICalendar? {
        let lastSelectedCalendarId = UserDefaults.shared.lastSelectedCalendarId
        return writableCalendars.first { $0.id == lastSelectedCalendarId } ?? writableCalendars.first
    }
}
