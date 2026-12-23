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
import Foundation
import InfomaniakCore
import InfomaniakDI
import MultiplatformCalendar
import Observation
import OSLog

@MainActor @Observable
final class EventFormViewModel {
    enum DatePickerId {
        case start
        case end

        var dateKeyPath: WritableKeyPath<EventDraft, Date> {
            switch self {
            case .start: \.startDate
            case .end: \.endDate
            }
        }

        var timeZoneKeyPath: WritableKeyPath<EventDraft, Foundation.TimeZone?> {
            switch self {
            case .start: \.startTimeZone
            case .end: \.endTimeZone
            }
        }
    }

    enum EditFormAction {
        case new
        case editDraft(occurrenceId: String, scope: RecurrenceScope)
    }

    private(set) var calendarSections = [UICalendarSection]()
    private var calendarsById = [String: UICalendar]()
    private var defaultEventAlarms = [EventAlarmDraft]()
    private var defaultAllDayEventAlarms = [EventAlarmDraft]()
    private var defaultAlarmsAccountId: CalendarAccount.ID?

    var draft: EventDraft
    private var originalDraft: EventDraft

    let editionMode: EditionMode
    private let trackingOrigin: CalendarViewMode?

    var validationErrors: Set<EventDraftValidator.ValidationError> {
        EventDraftValidator().validate(draft)
    }

    var isEdited: Bool {
        originalDraft != draft
    }

    var canSave: Bool {
        guard validationErrors.isEmpty else { return false }

        return editionMode.isCreation || isEdited
    }

    var selectedCalendar: UICalendar? {
        return calendar(withId: draft.calendarId)
    }

    var locationAvailabilityRequest: LocationAvailabilityRequest? {
        guard let calendar = selectedCalendar else { return nil }
        return LocationAvailabilityRequest(calendarId: calendar.id, draft: draft)
    }

    var isRecurrenceEdited: Bool {
        originalDraft.recurrence != draft.recurrence || originalDraft.customRecurrence != draft.customRecurrence
    }

    private var currentDuration: TimeInterval {
        return max(draft.endDate.timeIntervalSince(draft.startDate), 0)
    }

    init(editionMode: EditionMode, trackingOrigin: CalendarViewMode? = nil) {
        self.editionMode = editionMode
        self.trackingOrigin = trackingOrigin

        let draft: EventDraft
        switch editionMode {
        case .new(let selectedDate):
            draft = EventDraft.new(selectedDate: selectedDate)
            originalDraft = draft
        case .prefilled(let prefilledDraft):
            draft = prefilledDraft
            originalDraft = EventDraft(
                calendarId: prefilledDraft.calendarId,
                allDay: prefilledDraft.allDay,
                startDate: prefilledDraft.startDate,
                startTimeZone: prefilledDraft.startTimeZone,
                endDate: prefilledDraft.endDate,
                endTimeZone: prefilledDraft.endTimeZone
            )
        case .editDraft(let existingDraft, _):
            draft = existingDraft
            originalDraft = existingDraft
        }

        self.draft = draft
    }

    func saveEvent(action: EditFormAction) async throws {
        switch action {
        case .new:
            try await CreateEventUseCase().execute(draft: draft)
            if let trackingOrigin {
                Matomo.EventAction(mode: trackingOrigin, kind: .create).track()
            }
        case .editDraft(let occurrenceId, let scope):
            try await UpdateEventUseCase().execute(
                occurrenceId: occurrenceId,
                scope: scope,
                draft: draft
            )
            if let trackingOrigin {
                Matomo.EventAction(mode: trackingOrigin, kind: .edit).track()
            }
        }

        UserDefaults.shared.lastSelectedCalendarId = draft.calendarId
    }

    func generateMeetRoomUrl(calendarId: String) async throws -> String {
        @InjectService var calendarSDK: CalendarCoreGraph
        return try await calendarSDK.calendarManager.generateMeetRoom(calendarId: calendarId).url
    }

    func removeMeetRoom() {
        draft.meetRoomUrl = nil
    }

    func setAllDay(_ allDay: Bool) {
        guard draft.allDay != allDay else {
            return
        }

        draft.allDay = allDay
        draft.alarms = defaultAlarms(allDay: allDay)
    }

    func didChangeCalendar(calendarAccounts: [CalendarAccount.ID: CalendarAccount]) async {
        updateOrganizerForSelectedCalendar(calendarAccounts: calendarAccounts)
        await updateDefaultAlarmsForSelectedCalendar()
    }

    private func updateDefaultAlarmsForSelectedCalendar() async {
        guard let calendar = selectedCalendar, calendar.accountId != defaultAlarmsAccountId else { return }

        let defaultAlarmsStore = DefaultAlarmsStore()
        let eventAlarms = await defaultAlarmsStore.eventAlarms(calendarId: calendar.id)
        let allDayEventAlarms = defaultAlarmsStore.allDayEventAlarms(accountId: calendar.accountId)

        guard !Task.isCancelled, selectedCalendar?.accountId == calendar.accountId else { return }

        applyDefaultAlarms(eventAlarms: eventAlarms, allDayEventAlarms: allDayEventAlarms, accountId: calendar.accountId)
    }

    func applyDefaultAlarms(
        eventAlarms: [EventAlarmDraft],
        allDayEventAlarms: [EventAlarmDraft],
        accountId: CalendarAccount.ID
    ) {
        defaultEventAlarms = eventAlarms
        defaultAllDayEventAlarms = allDayEventAlarms
        defaultAlarmsAccountId = accountId

        guard case .new = editionMode else { return }

        let newAlarms = defaultAlarms(allDay: draft.allDay)
        if originalDraft.alarms == draft.alarms {
            originalDraft.alarms = newAlarms
        }
        draft.alarms = newAlarms
    }

    private func defaultAlarms(allDay: Bool) -> [EventAlarmDraft] {
        allDay ? defaultAllDayEventAlarms : defaultEventAlarms
    }

    func setRecurrence(_ recurrence: EventRecurrence) {
        if recurrence != .custom {
            draft.customRecurrence = originalDraft.customRecurrence
        } else if draft.recurrence != .custom {
            draft.customRecurrence = originalDraft.recurrence == .custom
                ? originalDraft.customRecurrence
                : CustomRecurrence(recurrence: draft.recurrence, startDate: draft.startDate, calendar: draft.recurrenceCalendar)
        }
        draft.recurrence = recurrence
    }

    /// Custom recurrence to start editing from, matching what selecting `.custom` would produce.
    func customRecurrenceToEdit() -> CustomRecurrence {
        if draft.recurrence == .custom, let customRecurrence = draft.customRecurrence {
            return customRecurrence
        }
        if originalDraft.recurrence == .custom, let customRecurrence = originalDraft.customRecurrence {
            return customRecurrence
        }
        return CustomRecurrence(recurrence: draft.recurrence, startDate: draft.startDate, calendar: draft.recurrenceCalendar)
    }

    func applyCustomRecurrence(_ customRecurrence: CustomRecurrence) {
        setRecurrence(.custom)
        draft.customRecurrence = customRecurrence
    }

    func customRecurrenceDescription() async -> String? {
        guard let customRecurrence = draft.customRecurrence else { return nil }
        return await customRecurrenceDescription(for: customRecurrence)
    }

    func customRecurrenceDescription(for customRecurrence: CustomRecurrence) async -> String? {
        if customRecurrence == originalDraft.customRecurrence,
           case .editDraft(_, let editingEvent) = editionMode,
           editingEvent.isOccurrence {
            @InjectService var calendarSDK: CalendarCoreGraph
            let id = OccurrenceId.companion.parse(value: editingEvent.occurrenceId)
            if let occurrence = try? await calendarSDK.calendarManager.getOccurrence(occurrenceId: id) {
                return try? await occurrence.toLocalizedRecurrenceString()
            }
        }

        var previewDraft = draft
        previewDraft.customRecurrence = customRecurrence
        return await previewDraft.localizedCustomRecurrenceDescription()
    }

    func setDate(_ date: Date, for pickerId: DatePickerId) {
        let duration = currentDuration
        let previousStartWeekday = Locale.Weekday(date: draft.startDate, calendar: draft.recurrenceCalendar)
        draft[keyPath: pickerId.dateKeyPath] = date
        fixInterval(keeping: pickerId, duration: duration)
        followStartWeekday(previousStartWeekday: previousStartWeekday)
    }

    /// Keeps a weekly recurrence on the start weekday when it only repeats on that implicit day.
    private func followStartWeekday(previousStartWeekday: Locale.Weekday) {
        guard draft.customRecurrence?.weekdays == [previousStartWeekday] else { return }
        let startWeekday = Locale.Weekday(date: draft.startDate, calendar: draft.recurrenceCalendar)
        draft.customRecurrence?.weekdays = [startWeekday]
    }

    private func fixInterval(keeping pickerId: DatePickerId, duration: TimeInterval) {
        guard draft.startDate > draft.endDate else { return }

        switch pickerId {
        case .start:
            draft.endDate = draft.startDate.addingTimeInterval(duration)
        case .end:
            draft.startDate = draft.endDate.addingTimeInterval(-duration)
        }
    }

    func setTimeZone(_ timeZone: Foundation.TimeZone, for pickerId: DatePickerId, calendar: Foundation.Calendar) {
        let oldTimeZone = draft[keyPath: pickerId.timeZoneKeyPath]
        guard oldTimeZone != timeZone else { return }

        let duration = currentDuration
        let isSharedTimeZone = draft.startTimeZone == draft.endTimeZone
        let editedPickerIds: [DatePickerId] = pickerId == .start && isSharedTimeZone ? [.start, .end] : [pickerId]

        for editedPickerId in editedPickerIds {
            draft[keyPath: editedPickerId.dateKeyPath] = draft[keyPath: editedPickerId.dateKeyPath].keepingLocalTime(
                from: oldTimeZone ?? .current,
                to: timeZone,
                calendar: calendar
            )
            draft[keyPath: editedPickerId.timeZoneKeyPath] = timeZone
        }
        fixInterval(keeping: pickerId, duration: duration)
    }

    @concurrent
    func observeCalendars() async {
        @InjectService var calendarSDK: CalendarCoreGraph
        for await sections in calendarSDK.calendarManager.observeCalendars() {
            await updateCalendarSections(sections.map { UICalendarSection(section: $0) })
        }
    }

    @concurrent
    func updateCalendarSections(_ sections: [UICalendarSection]) async {
        var updatedSections = [UICalendarSection]()
        var updatedCalendarsById = [String: UICalendar]()
        for section in sections {
            let writableCalendars = section.calendars.filter { $0.accessLevel.canWrite }
            guard !writableCalendars.isEmpty else { continue }

            updatedSections.append(UICalendarSection(
                accountId: section.accountId,
                organisationId: section.organisationId,
                organisationName: section.organisationName,
                calendars: writableCalendars
            ))
            for calendar in writableCalendars {
                updatedCalendarsById[calendar.id] = calendar
            }
        }

        await MainActor.run {
            guard !Task.isCancelled else { return }
            calendarSections = updatedSections
            calendarsById = updatedCalendarsById

            selectDraftDefaultCalendarIfNecessary()
        }
    }

    private func selectDraftDefaultCalendarIfNecessary() {
        guard editionMode.isCreation, selectedCalendar == nil else {
            return
        }

        let calendar = calendar(withId: UserDefaults.shared.lastSelectedCalendarId) ?? calendarSections.first?.calendars.first
        let calendarId = calendar?.id

        if draft.calendarId == originalDraft.calendarId {
            originalDraft.calendarId = calendarId
        }
        draft.calendarId = calendarId
    }

    private func calendar(withId calendarId: String?) -> UICalendar? {
        guard let calendarId else { return nil }
        return calendarsById[calendarId]
    }

    func currentUser(in calendarAccounts: [CalendarAccount.ID: CalendarAccount]) -> UserProfile? {
        guard let calendar = selectedCalendar else { return nil }
        return calendarAccounts[calendar.accountId]?.user
    }

    func updateOrganizerForSelectedCalendar(calendarAccounts: [CalendarAccount.ID: CalendarAccount]) {
        guard editionMode.isCreation else {
            return
        }

        if let currentUser = currentUser(in: calendarAccounts), let organizer = draft.organizer,
           organizer.email != currentUser.email.lowercased() {
            draft.replaceOrganizer(with: Organizer(user: currentUser))
        }
    }
}

private extension Date {
    func keepingLocalTime(
        from oldTimeZone: Foundation.TimeZone,
        to newTimeZone: Foundation.TimeZone,
        calendar: Foundation.Calendar
    ) -> Date {
        var calendar = calendar
        calendar.timeZone = oldTimeZone
        let components = calendar.dateComponents([.era, .year, .month, .day, .hour, .minute, .second], from: self)
        calendar.timeZone = newTimeZone
        guard let date = calendar.date(from: components) else {
            return self
        }
        return date
    }
}
