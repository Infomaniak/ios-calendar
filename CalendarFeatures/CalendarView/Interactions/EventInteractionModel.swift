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

enum EventMoveChange: Hashable {
    case offset(EventMoveOffset)
    case schedule(EventSchedule)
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
    static let snapInterval: TimeInterval = 15 * 60

    private static let hoverExitDelay = Duration.milliseconds(120)

    private(set) var placeholder: EventPlaceholder?
    private(set) var movingOccurrenceId: String?
    private(set) var isMovingAllDayEvent = false
    private(set) var isCommittingMove = false

    var presentedForm: EditionMode?

    var pendingMove: PendingEventMove?
    var pendingDeletion: UIEventSummary?
    var pendingReply: PendingEventReply?
    var alert: EventInteractionAlert?

    private var writableCalendars = [UICalendar]()

    @ObservationIgnored var undoManager: UndoManager?

    @ObservationIgnored private var grabOffset: TimeInterval?
    @ObservationIgnored private var grabDayOffset: Int?
    @ObservationIgnored private var hoverExitTask: Task<Void, Never>?

    var isMoving: Bool {
        return movingOccurrenceId != nil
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

    func beginCreation(at start: Date, isAllDay: Bool = false, calendar: Foundation.Calendar) {
        guard !isMoving else {
            return
        }

        let end: Date
        if isAllDay {
            end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        } else {
            end = start.addingTimeInterval(UserDefaults.shared.defaultEventDuration.timeInterval)
        }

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
        placeholder = nil
    }

    // MARK: - Move

    func hover(day: Date, proposedStart: Date, area: EventDropArea, calendar: Foundation.Calendar) -> Bool {
        guard let event = EventDragTracker.current, event.canEdit, !isCommittingMove, event.isAllDay || area != .allDayBar else {
            return false
        }

        hoverExitTask?.cancel()
        if movingOccurrenceId != event.occurrenceId {
            movingOccurrenceId = event.occurrenceId
            isMovingAllDayEvent = event.isAllDay
            grabOffset = nil
            grabDayOffset = nil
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
            if grabOffset == nil {
                let isSourceDay = calendar.isDate(event.displayStartDate, inSameDayAs: day)
                let offset = proposedStart.timeIntervalSince(event.displayStartDate)
                grabOffset = isSourceDay ? min(max(offset, 0), event.displayEndDate.timeIntervalSince(event.displayStartDate)) : 0
            }
            let sliceStart = Self.snappedStart(proposedStart.addingTimeInterval(-(grabOffset ?? 0)), in: day, calendar: calendar)
            let start = sliceStart.addingTimeInterval(-event.displayStartDate.timeIntervalSince(event.startDate))
            movedPlaceholder = EventPlaceholder(moving: event, to: start, calendar: calendar)
        } else {
            let hoveredDayOffset = dayOffset(from: event.displayStartDate, to: day, calendar: calendar)
            if grabDayOffset == nil {
                let isSourceDay = calendar.startOfDay(for: day) >= calendar.startOfDay(for: event.displayStartDate)
                    && calendar.startOfDay(for: day) < event.displayEndDate
                grabDayOffset = isSourceDay ? hoveredDayOffset : 0
            }
            let start = EventMoveOffset(days: hoveredDayOffset - (grabDayOffset ?? 0))
                .apply(to: event.startDate, calendar: calendar)
            movedPlaceholder = EventPlaceholder(moving: event, to: start, calendar: calendar)
        }

        if placeholder != movedPlaceholder {
            placeholder = movedPlaceholder
        }

        return true
    }

    func keepMoveAlive() -> Bool {
        guard isMoving, !isCommittingMove else {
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

    func drop(calendar: Foundation.Calendar) {
        let event = EventDragTracker.current
        EventDragTracker.end()
        guard let event, event.canEdit, let placeholder, case .move = placeholder.kind,
              let change = moveChange(of: event, to: placeholder, calendar: calendar)
        else {
            clearMove()
            return
        }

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
        Task {
            do {
                let previous = try await apply(change, to: event.occurrenceId, scope: scope, calendar: calendar)
                if !event.isRecurring {
                    registerUndo(occurrenceId: event.occurrenceId, change: .schedule(previous), redo: change, calendar: calendar)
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

    private func apply(
        _ change: EventMoveChange,
        to occurrenceId: String,
        scope: RecurrenceScope,
        calendar: Foundation.Calendar
    ) async throws -> EventSchedule {
        switch change {
        case .offset(let offset):
            return try await MoveEventUseCase().execute(
                occurrenceId: occurrenceId,
                offset: offset,
                scope: scope,
                calendar: calendar
            )
        case .schedule(let schedule):
            return try await MoveEventUseCase().execute(
                occurrenceId: occurrenceId,
                schedule: schedule,
                scope: scope,
                calendar: calendar
            )
        }
    }

    /// Registers `change` as the undo action, and `redo` as the action that reverts it.
    private func registerUndo(
        occurrenceId: String,
        change: EventMoveChange,
        redo: EventMoveChange,
        calendar: Foundation.Calendar
    ) {
        undoManager?.registerUndo(withTarget: self) { model in
            model.registerUndo(occurrenceId: occurrenceId, change: redo, redo: change, calendar: calendar)
            model.move(occurrenceId: occurrenceId, change: change, calendar: calendar)
        }
    }

    private func move(occurrenceId: String, change: EventMoveChange, calendar: Foundation.Calendar) {
        Task {
            do {
                _ = try await apply(change, to: occurrenceId, scope: .thisOccurrence, calendar: calendar)
            } catch {
                Logger.view.error("Failed to undo event move: \(error.localizedDescription)")
                alert = EventInteractionAlert(
                    title: CalendarResourcesStrings.moveEventErrorTitle,
                    message: error.localizedDescription
                )
            }
        }
    }

    private func clearMove() {
        hoverExitTask?.cancel()
        isCommittingMove = false
        movingOccurrenceId = nil
        isMovingAllDayEvent = false
        grabOffset = nil
        grabDayOffset = nil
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

    private func dayOffset(from date: Date, to day: Date, calendar: Foundation.Calendar) -> Int {
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: day)).day ?? 0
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
            offset = EventMoveOffset(days: dayOffset(from: event.startDate, to: placeholder.start, calendar: calendar))
        } else {
            offset = EventMoveOffset(from: event.startDate, to: placeholder.start, calendar: calendar)
        }
        return offset.isZero ? nil : .offset(offset)
    }

    // MARK: - Menu actions

    func edit(_ event: UIEventSummary, calendarAccounts: [CalendarAccount.ID: CalendarAccount]) {
        Task {
            do {
                @InjectService var calendarSDK: CalendarCoreGraph
                let (occurrence, editData) = try await calendarSDK.calendarManager
                    .getOccurrenceAndEditData(occurrenceId: event.occurrenceId)
                let email = calendarAccounts[Int(occurrence.accountIdValue)]?.user.email
                presentedForm = .editDraft(
                    draft: EventDraft(event: occurrence, editData: editData),
                    editingEvent: UIEventDetails(event: occurrence, userEmail: email)
                )
            } catch {
                Logger.view.error("Failed to load event edit data: \(error.localizedDescription)")
                alert = EventInteractionAlert(title: CalendarResourcesStrings.editEventTitle, message: error.localizedDescription)
            }
        }
    }

    func duplicate(_ event: UIEventSummary) {
        Task {
            do {
                @InjectService var calendarSDK: CalendarCoreGraph
                let (occurrence, editData) = try await calendarSDK.calendarManager
                    .getOccurrenceAndEditData(occurrenceId: event.occurrenceId)
                presentedForm = .prefilled(draft: EventDraft(event: occurrence, editData: editData))
            } catch {
                Logger.view.error("Failed to load event to duplicate: \(error.localizedDescription)")
                alert = EventInteractionAlert(
                    title: CalendarResourcesStrings.createEventTitle,
                    message: error.localizedDescription
                )
            }
        }
    }

    func delete(_ event: UIEventSummary, scope: RecurrenceScope) {
        pendingDeletion = nil
        Task {
            do {
                try await DeleteEventUseCase().execute(occurrenceId: event.occurrenceId, scope: scope)
            } catch {
                Logger.view.error("Failed to delete event: \(error.localizedDescription)")
                alert = EventInteractionAlert(
                    title: CalendarResourcesStrings.deleteEventErrorTitle,
                    message: error.localizedDescription
                )
            }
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

        Task {
            do {
                try await UpdateParticipationStatusUseCase().execute(reply: reply, occurrenceId: event.occurrenceId, scope: scope)
            } catch {
                Logger.view.error("Failed to update participation status: \(error.localizedDescription)")
                alert = EventInteractionAlert(
                    title: CalendarResourcesStrings.replyEventErrorTitle,
                    message: error.localizedDescription
                )
            }
        }
    }

    // MARK: - Utils

    private func getDefaultWritableCalendar() -> UICalendar? {
        guard let lastSelectedCalendarId = UserDefaults.shared.lastSelectedCalendarId,
              let lastSelectedCalendar = writableCalendars.first(where: { $0.id == lastSelectedCalendarId })
        else { return writableCalendars.first }

        return lastSelectedCalendar
    }
}
