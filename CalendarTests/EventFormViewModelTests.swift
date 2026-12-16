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

@testable import CalendarCore
@testable import CalendarCoreUI
@testable import CalendarEventFormView
import Foundation
import InfomaniakCore
import InfomaniakLogin
import MultiplatformCalendar
import SwiftUI
import Testing

@MainActor
struct EventFormViewModelTests {
    private let calendar = Foundation.Calendar(identifier: .gregorian)

    @Test(arguments: [true, false])
    func newEventSelectsLastSavedWritableCalendarOrFallsBackToFirst(isSavedCalendarAvailable: Bool) async {
        let previousCalendarId = UserDefaults.shared.lastSelectedCalendarId
        defer { UserDefaults.shared.lastSelectedCalendarId = previousCalendarId }
        UserDefaults.shared.lastSelectedCalendarId = "saved"

        let viewModel = EventFormViewModel(editionMode: .new(selectedDate: Date()))
        #expect(!viewModel.canSave)
        let first = makeCalendar(id: "first")
        let saved = makeCalendar(id: "saved")
        await viewModel.updateCalendarSections([makeSection(isSavedCalendarAvailable ? [first, saved] : [first])])

        #expect(viewModel.draft.calendarId == (isSavedCalendarAvailable ? saved.id : first.id))
        #expect(viewModel.isEdited == false)
        #expect(viewModel.canSave)
        #expect(UserDefaults.shared.lastSelectedCalendarId == "saved")

        viewModel.draft.calendarId = first.id
        await viewModel.updateCalendarSections([makeSection([first, saved])])
        #expect(viewModel.draft.calendarId == first.id)
    }

    @Test
    func editingEventKeepsItsCalendarRatherThanUsingLastSavedCalendar() async {
        let previousCalendarId = UserDefaults.shared.lastSelectedCalendarId
        defer { UserDefaults.shared.lastSelectedCalendarId = previousCalendarId }
        UserDefaults.shared.lastSelectedCalendarId = "saved"

        let draft = EventDraft(
            calendarId: "event",
            startDate: Date(),
            endDate: Date().addingTimeInterval(3600)
        )
        let viewModel = EventFormViewModel(editionMode: .editDraft(draft: draft, editingEvent: .preview))
        await viewModel.updateCalendarSections([makeSection([makeCalendar(id: "saved")])])

        #expect(viewModel.draft.calendarId == "event")
        #expect(viewModel.isEdited == false)
        #expect(!viewModel.canSave)

        viewModel.draft.title = "Updated title"
        #expect(viewModel.canSave)
    }

    @Test(arguments: [true, false])
    func prefilledDraftKeepsItsWritableCalendarAndIsSavableOnlyWhenDuplicated(isDuplicate: Bool) async {
        let draft = EventDraft(
            calendarId: "event",
            title: isDuplicate ? "Duplicated event" : "",
            startDate: Date(),
            endDate: Date().addingTimeInterval(3600)
        )
        let viewModel = EventFormViewModel(editionMode: .prefilled(draft: draft))
        await viewModel.updateCalendarSections([makeSection([makeCalendar(id: "first"), makeCalendar(id: "event")])])

        #expect(viewModel.draft.calendarId == "event")
        #expect(viewModel.draft.startDate == draft.startDate)
        #expect(viewModel.isEdited == isDuplicate)
    }

    @Test
    func prefilledDraftWithAttendeesGetsCurrentUserAsOrganizer() async {
        let foreignOrganizer = Organizer(email: "organizer@example.com", displayName: "Organizer", contact: nil)
        let draft = EventDraft(
            calendarId: "event",
            title: "Duplicated event",
            startDate: Date(),
            endDate: Date().addingTimeInterval(3600),
            attendees: [Attendee(organizer: foreignOrganizer)],
            organizer: foreignOrganizer
        )
        let viewModel = EventFormViewModel(editionMode: .prefilled(draft: draft))
        await viewModel.updateCalendarSections([makeSection([makeCalendar(id: "event")])])

        let account = CalendarAccount(
            token: ApiToken(
                accessToken: "token",
                expiresIn: 3600,
                refreshToken: nil,
                scope: "",
                tokenType: "Bearer",
                userId: 1,
                expirationDate: nil
            ),
            user: UserProfile(id: 1, displayName: "User", firstName: "Test", lastName: "User", email: "User@example.com"),
            davCredentials: DavCredentials(username: "user", password: "password")
        )
        viewModel.updateOrganizerForSelectedCalendar(calendarAccounts: [account.id: account])

        #expect(viewModel.draft.organizer?.email == "user@example.com")
        #expect(viewModel.draft.attendees.map(\.email) == ["user@example.com"])
    }

    @Test
    func editingPrefillsStoredValuesWithoutMarkingFormChanged() throws {
        let original = try EventDraft(
            calendarId: "0",
            title: "Stored title",
            description: "Stored description\nwith multiple lines",
            location: .place(text: "Stored location, 123 Street"),
            startDate: date("2026-09-22T10:10:00Z"),
            startTimeZone: timeZone("Europe/Zurich"),
            endDate: date("2026-09-22T11:10:00Z"),
            endTimeZone: timeZone("Europe/Zurich"),
            isOccupied: false
        )
        let editData = try original.toEventEditData()
        let draft = makeDraft(editData: editData)
        let viewModel = EventFormViewModel(editionMode: .editDraft(draft: draft, editingEvent: .preview))

        #expect(viewModel.draft.title == original.title)
        #expect(viewModel.draft.description == original.description)
        #expect(viewModel.draft.location == original.location)
        #expect(viewModel.draft.startDate == original.startDate)
        #expect(viewModel.draft.endDate == original.endDate)
        #expect(viewModel.draft.startTimeZone == original.startTimeZone)
        #expect(viewModel.draft.calendarId == original.calendarId)
        #expect(viewModel.draft.isOccupied == false)
        #expect(viewModel.isEdited == false)
    }

    @Test
    func emptyStoredLocationIsMappedToNil() throws {
        let draft = EventDraft(
            calendarId: "0", location: .place(text: ""),
            startDate: Date(timeIntervalSince1970: 1000),
            endDate: Date(timeIntervalSince1970: 4600)
        )
        let editData = try draft.toEventEditData()
        let mapped = makeDraft(editData: editData)
        #expect(mapped.location == nil)
    }

    @Test
    func changingLocationKindMarksFormEdited() {
        let draft = EventDraft(
            calendarId: "0", location: .place(text: "Meeting room"),
            startDate: Date(timeIntervalSince1970: 1000),
            endDate: Date(timeIntervalSince1970: 4600)
        )
        let model = EventFormViewModel(editionMode: .editDraft(draft: draft, editingEvent: .preview))

        model.draft.location = .room(uuid: "room")
        #expect(model.isEdited)
        model.draft.location = .place(text: "Meeting room")
        #expect(!model.isEdited)
    }

    @Test
    func bookableRoomRoundTripsThroughEditData() throws {
        let draft = EventDraft(
            calendarId: "0", location: .room(uuid: "room"),
            startDate: Date(timeIntervalSince1970: 1000),
            endDate: Date(timeIntervalSince1970: 4600)
        )
        let editData = try draft.toEventEditData()
        let mapped = makeDraft(editData: editData)
        #expect(mapped.location == .room(uuid: "room"))
    }

    @Test(arguments: [
        (EventFormViewModel.DatePickerId.start, "2026-09-22T09:10:00Z", "2026-09-22T09:10:00Z", "2026-09-22T11:10:00Z"),
        (.start, "2026-09-22T10:40:00Z", "2026-09-22T10:40:00Z", "2026-09-22T11:10:00Z"),
        (.start, "2026-09-22T11:10:00Z", "2026-09-22T11:10:00Z", "2026-09-22T11:10:00Z"),
        (.start, "2026-09-22T12:10:00Z", "2026-09-22T12:10:00Z", "2026-09-22T13:10:00Z"),
        (.end, "2026-09-22T09:10:00Z", "2026-09-22T08:10:00Z", "2026-09-22T09:10:00Z"),
        (.end, "2026-09-22T10:40:00Z", "2026-09-22T10:10:00Z", "2026-09-22T10:40:00Z"),
        (.end, "2026-09-22T10:10:00Z", "2026-09-22T10:10:00Z", "2026-09-22T10:10:00Z")
    ])
    func settingDateShiftsOtherBoundOnlyWhenNecessary(
        pickerId: EventFormViewModel.DatePickerId,
        newDate: String,
        expectedStart: String,
        expectedEnd: String
    ) throws {
        let viewModel = try makeViewModel()

        try viewModel.setDate(date(newDate), for: pickerId)

        #expect(try viewModel.draft.startDate == date(expectedStart))
        #expect(try viewModel.draft.endDate == date(expectedEnd))
        #expect(viewModel.validationErrors.isEmpty)
    }

    @Test(arguments: [EventFormViewModel.DatePickerId.start, .end])
    func settingDateOnInvalidDraftUsesZeroDuration(pickerId: EventFormViewModel.DatePickerId) throws {
        let viewModel = try makeViewModel(start: "2026-09-22T12:10:00Z", end: "2026-09-22T11:10:00Z")
        let newDate = try date(pickerId == .start ? "2026-09-22T13:10:00Z" : "2026-09-22T09:10:00Z")

        viewModel.setDate(newDate, for: pickerId)

        #expect(viewModel.draft.startDate == newDate)
        #expect(viewModel.draft.endDate == newDate)
    }

    @Test(arguments: [
        ("Europe/Zurich", "2026-09-22T08:10:00Z", "2026-09-22T09:10:00Z"),
        ("America/New_York", "2026-09-22T14:10:00Z", "2026-09-22T15:10:00Z"),
        ("Asia/Kathmandu", "2026-09-22T04:25:00Z", "2026-09-22T05:25:00Z"),
        ("Pacific/Kiritimati", "2026-09-21T20:10:00Z", "2026-09-21T21:10:00Z")
    ])
    func startTimeZoneChangePreservesBothLocalTimes(
        identifier: String,
        expectedStart: String,
        expectedEnd: String
    ) throws {
        let viewModel = try makeViewModel()
        let newTimeZone = try timeZone(identifier)

        viewModel.setTimeZone(newTimeZone, for: .start, calendar: calendar)

        #expect(try viewModel.draft.startDate == date(expectedStart))
        #expect(try viewModel.draft.endDate == date(expectedEnd))
        #expect(viewModel.draft.startTimeZone == newTimeZone)
        #expect(viewModel.draft.endTimeZone == newTimeZone)
        #expect(viewModel.validationErrors.isEmpty)
    }

    @Test(arguments: [
        ("2026-09-22T10:00:00Z", "2026-09-22T08:30:00Z", "2026-09-22T09:00:00Z"),
        ("2026-09-22T10:30:00Z", "2026-09-22T09:30:00Z", "2026-09-22T09:30:00Z"),
        ("2026-09-22T12:00:00Z", "2026-09-22T09:30:00Z", "2026-09-22T11:00:00Z")
    ])
    func endTimeZoneChangePreservesLocalTimeAndKeepsIntervalValid(
        end: String,
        expectedStart: String,
        expectedEnd: String
    ) throws {
        let viewModel = try makeViewModel(
            start: "2026-09-22T09:30:00Z",
            end: end,
            startTimeZone: "Europe/Zurich",
            endTimeZone: "Europe/Zurich"
        )
        let newTimeZone = try timeZone("Etc/GMT-3")

        viewModel.setTimeZone(newTimeZone, for: .end, calendar: calendar)

        #expect(try viewModel.draft.startDate == date(expectedStart))
        #expect(try viewModel.draft.startTimeZone == timeZone("Europe/Zurich"))
        #expect(try viewModel.draft.endDate == date(expectedEnd))
        #expect(viewModel.draft.endTimeZone == newTimeZone)
        #expect(viewModel.validationErrors.isEmpty)
    }

    @Test(arguments: [
        ("Etc/GMT-3", "2026-09-22T07:10:00Z", "2026-09-22T11:10:00Z"),
        ("America/New_York", "2026-09-22T14:10:00Z", "2026-09-22T15:10:00Z")
    ])
    func startTimeZoneChangeKeepsIndependentEndTimeZone(
        identifier: String,
        expectedStart: String,
        expectedEnd: String
    ) throws {
        let viewModel = try makeViewModel(endTimeZone: "Europe/Zurich")
        let newTimeZone = try timeZone(identifier)

        viewModel.setTimeZone(newTimeZone, for: .start, calendar: calendar)

        #expect(try viewModel.draft.startDate == date(expectedStart))
        #expect(viewModel.draft.startTimeZone == newTimeZone)
        #expect(try viewModel.draft.endDate == date(expectedEnd))
        #expect(try viewModel.draft.endTimeZone == timeZone("Europe/Zurich"))
        #expect(viewModel.validationErrors.isEmpty)
    }

    @Test(arguments: [
        ("2026-01-22T10:10:00Z", "2026-01-22T11:10:00Z", "2026-01-22T09:10:00Z", "2026-01-22T10:10:00Z"),
        ("2026-07-22T10:10:00Z", "2026-07-22T11:10:00Z", "2026-07-22T08:10:00Z", "2026-07-22T09:10:00Z"),
        ("2026-03-29T01:30:00Z", "2026-03-29T03:30:00Z", "2026-03-29T00:30:00Z", "2026-03-29T01:30:00Z")
    ])
    func timeZoneChangeUsesDaylightSavingOffsetAtEachDate(
        start: String,
        end: String,
        expectedStart: String,
        expectedEnd: String
    ) throws {
        let viewModel = try makeViewModel(start: start, end: end)

        try viewModel.setTimeZone(timeZone("Europe/Zurich"), for: .start, calendar: calendar)

        #expect(try viewModel.draft.startDate == date(expectedStart))
        #expect(try viewModel.draft.endDate == date(expectedEnd))
        #expect(viewModel.validationErrors.isEmpty)
    }

    @Test
    func changingSharedTimeZoneKeepsZeroDuration() throws {
        let viewModel = try makeViewModel(end: "2026-09-22T10:10:00Z")

        try viewModel.setTimeZone(timeZone("America/New_York"), for: .start, calendar: calendar)

        #expect(try viewModel.draft.startDate == date("2026-09-22T14:10:00Z"))
        #expect(viewModel.draft.endDate == viewModel.draft.startDate)
        #expect(viewModel.validationErrors.isEmpty)
    }

    @Test(arguments: [EventFormViewModel.DatePickerId.start, .end])
    func selectingSameTimeZoneLeavesDraftUnchanged(pickerId: EventFormViewModel.DatePickerId) throws {
        let viewModel = try makeViewModel()
        viewModel.draft.startDate += 0.125
        viewModel.draft.endDate += 0.125
        let originalDraft = viewModel.draft

        try viewModel.setTimeZone(timeZone("Etc/UTC"), for: pickerId, calendar: calendar)

        #expect(viewModel.draft == originalDraft)
    }

    @Test
    func editingAlarmsMarksFormChanged() throws {
        let viewModel = try makeViewModel()

        viewModel.draft.alarms.append(EventAlarmDraft(offset: .oneHourBefore))

        #expect(viewModel.isEdited)
    }

    @Test
    func addingThenRemovingAlarmRestoresUnchangedForm() throws {
        let viewModel = try makeViewModel()
        let originalDraft = viewModel.draft
        let alarm = EventAlarmDraft(action: .email, offset: .oneHourBefore)

        viewModel.draft.alarms.append(alarm)
        #expect(viewModel.isEdited)

        viewModel.draft.alarms.removeAll { $0.id == alarm.id }

        #expect(viewModel.draft == originalDraft)
        #expect(!viewModel.isEdited)
    }

    @Test
    func emptyAlarmRowAddsAlarmsAndStaysEmpty() throws {
        let viewModel = try makeViewModel()
        let rows = makeAlarmRows(viewModel: viewModel)
        let binding = rows.newAlarmBinding
        let first = EventAlarmDraft(action: .email, offset: .oneHourBefore)
        let second = EventAlarmDraft(action: .email, offset: .fiveMinutesBefore)

        #expect(binding.wrappedValue == nil)
        binding.wrappedValue = nil
        #expect(viewModel.draft.alarms.isEmpty)
        #expect(!viewModel.isEdited)

        binding.wrappedValue = first
        #expect(binding.wrappedValue == nil)
        binding.wrappedValue = second
        binding.wrappedValue = nil

        #expect(viewModel.draft.alarms == [first, second])
        #expect(binding.wrappedValue == nil)
    }

    @Test
    func settingAlarmToNoneRemovesOnlyThatRow() throws {
        let viewModel = try makeViewModel()
        let first = EventAlarmDraft(action: .email, offset: .oneDayBefore)
        let middle = EventAlarmDraft(action: .email, offset: .oneHourBefore)
        let last = EventAlarmDraft(action: .email, offset: .fiveMinutesBefore)
        let notification = EventAlarmDraft(offset: .atTimeOfEvent)
        viewModel.draft.alarms = [notification, first, middle, last]
        let rows = makeAlarmRows(viewModel: viewModel)

        let middleBinding = rows.alarmBinding(for: middle)
        middleBinding.wrappedValue = nil
        #expect(viewModel.draft.alarms.map(\.id) == [notification.id, first.id, last.id])
        #expect(middleBinding.wrappedValue == nil)

        rows.alarmBinding(for: first).wrappedValue = nil
        #expect(viewModel.draft.alarms.map(\.id) == [notification.id, last.id])

        rows.alarmBinding(for: last).wrappedValue = nil
        #expect(viewModel.draft.alarms == [notification])

        let editData = try viewModel.draft.toEventEditData()
        let alarms = try #require(editData.alarms as? AlarmListEditReplace)
        #expect(alarms.alarms.count == 1)
        #expect(UIAlarmTrigger(alarmTrigger: alarms.alarms[0].trigger) == notification.trigger)
    }

    @Test
    func alarmBindingsFollowIdentityAfterOtherRowsAreRemoved() throws {
        let viewModel = try makeViewModel()
        let first = EventAlarmDraft(action: .email, offset: .oneHourBefore)
        let second = EventAlarmDraft(action: .email, offset: .fiveMinutesBefore)
        viewModel.draft.alarms = [first, second]
        let rows = makeAlarmRows(viewModel: viewModel)
        let firstBinding = rows.alarmBinding(for: first)
        let secondBinding = rows.alarmBinding(for: second)

        firstBinding.wrappedValue = nil
        secondBinding.wrappedValue = second.newWith(offset: .oneDayBefore)

        #expect(viewModel.draft.alarms == [second.newWith(offset: .oneDayBefore)])
        firstBinding.wrappedValue = first.newWith(offset: .oneHourBefore)
        #expect(viewModel.draft.alarms == [second.newWith(offset: .oneDayBefore)])
    }

    @Test
    func changingAlarmTypeUpdatesSameAlarmWithoutDuplicatingIt() throws {
        let viewModel = try makeViewModel()
        let alarm = EventAlarmDraft(action: .email, offset: .oneHourBefore)
        viewModel.draft.alarms = [alarm]
        let rows = makeAlarmRows(viewModel: viewModel)
        let updated = EventAlarmDraft(id: alarm.id, action: .display, trigger: .relative(offset: -600, relatedTo: .start))

        rows.alarmBinding(for: alarm).wrappedValue = updated

        #expect(viewModel.draft.alarms == [updated])
        #expect(viewModel.draft.alarms[0].id == alarm.id)
    }

    @Test
    func prefilledAlarmsDoNotMarkFormChanged() throws {
        let original = try EventDraft(
            calendarId: "0",
            startDate: date("2026-09-22T10:10:00Z"),
            startTimeZone: timeZone("Europe/Zurich"),
            endDate: date("2026-09-22T11:10:00Z"),
            endTimeZone: timeZone("Europe/Zurich")
        )
        let editData = try original.toEventEditData()
        let draft = makeDraft(editData: editData, alarms: [
            EventAlarm(
                action: AlarmActionEmail(),
                trigger: AlarmTriggerRelative(offset: KotlinDuration.rawValue(fromTimeInterval: -3600), relatedTo: .start),
                id: nil
            ),
            EventAlarm(
                action: AlarmActionDisplay(),
                trigger: AlarmTriggerRelative(offset: KotlinDuration.rawValue(fromTimeInterval: -300), relatedTo: .start),
                id: nil
            )
        ])
        let viewModel = EventFormViewModel(
            editionMode: .editDraft(draft: draft, editingEvent: .preview)
        )

        #expect(viewModel.draft.alarms.count == 2)
        #expect(viewModel.draft.alarms.map(\.action) == [.email, .display])
        #expect(viewModel.draft.alarms.map(\.trigger) == [
            AlarmOffset.oneHourBefore.trigger,
            .relative(offset: -300, relatedTo: .start)
        ])
        #expect(viewModel.isEdited == false)
    }

    @Test
    func newEventAppliesAccountDefaultAlarmsAndAllDayToggleSwapsThem() async {
        let manager = TemporaryDefaultAlarmsManager()
        let previousDefaultAlarms = await manager.defaultAlarms(accountId: 1)

        let eventAlarm = EventAlarmDraft(action: .display, offset: .tenMinutesBefore)
        let allDayAlarm = EventAlarmDraft(action: .email, trigger: AllDayAlarmOffset.oneDayBefore.trigger)
        await manager.setDefaultAlarms(
            DefaultAlarms(eventAlarms: [eventAlarm], allDayEventAlarms: [allDayAlarm]),
            accountId: 1
        )

        let viewModel = EventFormViewModel(editionMode: .new(selectedDate: Date()))
        await viewModel.updateCalendarSections([makeSection([makeCalendar(id: "first")])])
        await viewModel.didChangeCalendar(calendarAccounts: [:])

        #expect(viewModel.draft.alarms.map(\.trigger) == [eventAlarm.trigger])
        #expect(!viewModel.isEdited)

        viewModel.setAllDay(true)
        #expect(viewModel.draft.alarms.map(\.action) == [.email])
        #expect(viewModel.draft.alarms.map(\.trigger) == [allDayAlarm.trigger])

        viewModel.setAllDay(false)
        #expect(viewModel.draft.alarms.map(\.trigger) == [eventAlarm.trigger])

        await manager.setDefaultAlarms(previousDefaultAlarms, accountId: 1)
    }

    @Test
    func changingCalendarAccountResetsAlarmsOnlyWhenDefaultAlarmsDiffer() async {
        let manager = TemporaryDefaultAlarmsManager()
        let accountIds = [-101, -102, -103]

        let tenMinutes = EventAlarmDraft(action: .display, offset: .tenMinutesBefore)
        let oneHour = EventAlarmDraft(action: .email, offset: .oneHourBefore)
        await manager.setDefaultAlarms(DefaultAlarms(eventAlarms: [tenMinutes], allDayEventAlarms: []), accountId: -101)
        await manager.setDefaultAlarms(DefaultAlarms(eventAlarms: [tenMinutes], allDayEventAlarms: []), accountId: -102)
        await manager.setDefaultAlarms(DefaultAlarms(eventAlarms: [oneHour], allDayEventAlarms: []), accountId: -103)

        let viewModel = EventFormViewModel(editionMode: .new(selectedDate: Date()))
        await viewModel.updateCalendarSections(accountIds.map {
            makeSection([makeCalendar(id: "\($0)", accountId: $0)], accountId: $0)
        })
        viewModel.draft.calendarId = "-101"
        await viewModel.didChangeCalendar(calendarAccounts: [:])
        #expect(viewModel.draft.alarms.map(\.trigger) == [tenMinutes.trigger])

        let userAlarm = EventAlarmDraft(action: .email, offset: .oneDayBefore)
        viewModel.draft.alarms.append(userAlarm)

        viewModel.draft.calendarId = "-102"
        await viewModel.didChangeCalendar(calendarAccounts: [:])
        #expect(viewModel.draft.alarms.contains(userAlarm))

        viewModel.draft.calendarId = "-103"
        await viewModel.didChangeCalendar(calendarAccounts: [:])
        #expect(viewModel.draft.alarms.map(\.trigger) == [oneHour.trigger])

        for accountId in accountIds {
            await manager.setDefaultAlarms(.empty, accountId: accountId)
        }
    }

    @Test
    func editingEventKeepsItsAlarmsUntilAllDayIsToggled() async {
        let alarm = EventAlarmDraft(action: .email, offset: .oneHourBefore)
        let draft = EventDraft(
            calendarId: "first",
            startDate: Date(),
            endDate: Date().addingTimeInterval(3600),
            alarms: [alarm]
        )
        let viewModel = EventFormViewModel(editionMode: .editDraft(draft: draft, editingEvent: .preview))
        await viewModel.updateCalendarSections([makeSection([makeCalendar(id: "first")])])
        await viewModel.didChangeCalendar(calendarAccounts: [:])

        #expect(viewModel.draft.alarms == [alarm])

        viewModel.setAllDay(true)
        #expect(!viewModel.draft.alarms.contains(alarm))
    }

    @Test(arguments: [
        (AllDayAlarmOffset.sameDay.trigger, AllDayAlarmTime(daysBefore: 0, secondsFromMidnight: 9 * 3600)),
        (AllDayAlarmOffset.oneWeekBefore.trigger, AllDayAlarmTime(daysBefore: 7, secondsFromMidnight: 9 * 3600)),
        (UIAlarmTrigger.relative(offset: -86400, relatedTo: .start), AllDayAlarmTime(daysBefore: 1, secondsFromMidnight: 0))
    ])
    func allDayTriggerRoundTripsDaysBeforeAndTimeOfDay(trigger: UIAlarmTrigger, expected: AllDayAlarmTime) {
        #expect(trigger.allDayTime == expected)
        #expect(UIAlarmTrigger
            .allDay(daysBefore: expected.daysBefore, secondsFromMidnight: expected.secondsFromMidnight) == trigger)
    }

    private func makeDraft(editData: EventEditData, alarms: [EventAlarm] = []) -> EventDraft {
        EventDraft(
            editData: editData,
            calendarId: "0",
            attendees: [],
            alarms: alarms,
            classification: .public,
            sourceColor: 0
        )
    }

    private func makeAlarmRows(viewModel: EventFormViewModel) -> EventAlarmTypeRowsView {
        EventAlarmTypeRowsView(
            alarms: Binding(get: { viewModel.draft.alarms }, set: { viewModel.draft.alarms = $0 }),
            action: .email,
            isAllDay: false,
            canAddAlarm: true
        )
    }

    private func makeViewModel(
        start: String = "2026-09-22T10:10:00Z",
        end: String = "2026-09-22T11:10:00Z",
        startTimeZone: String = "Etc/UTC",
        endTimeZone: String = "Etc/UTC"
    ) throws -> EventFormViewModel {
        let draft = try EventDraft(
            calendarId: "calendar-id",
            startDate: date(start),
            startTimeZone: timeZone(startTimeZone),
            endDate: date(end),
            endTimeZone: timeZone(endTimeZone)
        )
        return EventFormViewModel(editionMode: .editDraft(draft: draft, editingEvent: .preview))
    }

    private func makeSection(_ calendars: [UICalendar], accountId: Int = 1) -> UICalendarSection {
        UICalendarSection(accountId: accountId, organisationId: nil, organisationName: nil, calendars: calendars)
    }

    private func makeCalendar(id: String, accountId: Int = 1) -> UICalendar {
        UICalendar(
            id: id,
            displayName: id,
            colorArgb: 0,
            accountId: accountId,
            isVisible: true,
            accessLevel: .owner
        )
    }

    private func date(_ value: String) throws -> Date {
        try #require(ISO8601DateFormatter().date(from: value))
    }

    private func timeZone(_ identifier: String) throws -> Foundation.TimeZone {
        let timeZone = Foundation.TimeZone(identifier: identifier)
        return try #require(timeZone)
    }
}
