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
import CalendarEditableAttendees
import CalendarResources
import DesignSystem
import ESDSFoundation
import ESDSSymbols
import InfomaniakCoreUIResources
import MultiplatformCalendar
import OSLog
import SwiftUI

public enum EditionMode: Hashable, Identifiable {
    case new(selectedDate: Date)
    case prefilled(draft: EventDraft)
    case editDraft(draft: EventDraft, editingEvent: UIEventDetails)

    public var id: Self {
        return self
    }

    var isCreation: Bool {
        switch self {
        case .new, .prefilled:
            return true
        case .editDraft:
            return false
        }
    }

    var navigationTitle: String {
        switch self {
        case .new, .prefilled:
            return CalendarResourcesStrings.createEventTitle
        case .editDraft:
            return CalendarResourcesStrings.editEventTitle
        }
    }
}

public struct EventFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar

    @Environment(\.calendarAccounts) private var calendarAccounts
    @Environment(\.esdsTheme) private var theme

    @State private var viewModel: EventFormViewModel

    @State private var expandedDatePickerId: EventFormViewModel.DatePickerId?
    @State private var isSaving = false
    @State private var saveErrorMessage: CalendarError?

    @State private var isShowingAttendeesList = false
    @State private var isShowingCustomRecurrence = false
    @State private var isShowingRecurrenceScope = false
    @State private var isShowingDiscardConfirmation = false

    @State private var hasFocusedKeyboardOnce = false
    @FocusState private var isTitleFocused: Bool

    private let isSheetRoot: Bool

    private var allDayBinding: Binding<Bool> {
        Binding(
            get: { viewModel.draft.allDay },
            set: { viewModel.setAllDay($0) }
        )
    }

    private var recurrenceBinding: Binding<EventRecurrence> {
        Binding(
            get: { viewModel.draft.recurrence },
            set: { recurrence in
                if recurrence == .custom {
                    isShowingCustomRecurrence = true
                } else {
                    viewModel.setRecurrence(recurrence)
                }
            }
        )
    }

    public init(editionMode: EditionMode, isSheetRoot: Bool = false) {
        self.isSheetRoot = isSheetRoot
        _viewModel = State(wrappedValue: EventFormViewModel(editionMode: editionMode))
    }

    public var body: some View {
        Form {
            Section {
                HStack {
                    EventColorPicker(selectedColor: $viewModel.draft.colorArgb, calendarId: viewModel.draft.calendarId)
                    TextField(CalendarResourcesStrings.eventTitle, text: $viewModel.draft.title)
                        .fontWeight(.bold)
                        .focused($isTitleFocused)
                }
            } footer: {
                if viewModel.validationErrors.contains(.titleTooLong) {
                    TextFieldLengthErrorView(
                        error: .titleTooLong,
                        textFieldLength: viewModel.draft.title.count,
                        maximumLength: EventDraftValidator.maximumTitleCharacterCount
                    )
                }
            }

            Section {
                Toggle(CalendarResourcesStrings.allDayLabel, isOn: allDayBinding)

                ExpandableDatePicker(
                    date: dateBinding(for: .start),
                    expandedPickerId: $expandedDatePickerId,
                    timeZone: timeZoneBinding(for: .start),
                    id: .start,
                    label: CalendarResourcesStrings.startLabel,
                    canSelectHour: !viewModel.draft.allDay
                )

                ExpandableDatePicker(
                    date: dateBinding(for: .end),
                    expandedPickerId: $expandedDatePickerId,
                    timeZone: timeZoneBinding(for: .end),
                    id: .end,
                    label: CalendarResourcesStrings.endLabel,
                    canSelectHour: !viewModel.draft.allDay
                )

                EventRecurrenceRowView(recurrence: recurrenceBinding)

                if viewModel.draft.recurrence == .custom {
                    Button {
                        isShowingCustomRecurrence = true
                    } label: {
                        CustomRecurrenceSummaryRow(
                            recurrence: viewModel.draft.customRecurrence,
                            startDate: viewModel.draft.startDate,
                            describe: viewModel.customRecurrenceDescription
                        )
                    }
                }
            }

            Section {
                Button {
                    isShowingAttendeesList = true
                } label: {
                    EventAttendeesCell(attendees: viewModel.draft.attendees.map { UIAttendee(attendee: $0) })
                }
                .sheet(isPresented: $isShowingAttendeesList) {
                    NavigationStack {
                        EditableAttendeesList(
                            attendees: $viewModel.draft.attendees,
                            organizer: $viewModel.draft.organizer,
                            currentUser: viewModel.currentUser(in: calendarAccounts)
                        )
                        .closeToolbarItem { isShowingAttendeesList = false }
                    }
                }
            }

            Section {
                KMeetRoomRowView(viewModel: viewModel)
                LocationPickerButton(location: $viewModel.draft.location, request: viewModel.locationAvailabilityRequest)
            }

            Section {
                HStack(alignment: .iconAndMultilineTextAlignment, spacing: IKPadding.small) {
                    ESDSSymbols.listLeft.image
                        .font(.system(size: IKIconSize.large.rawValue))
                        .foregroundStyle(theme.color.contentSecondary)
                        .accessibilityHidden(true)

                    TextField(CalendarResourcesStrings.descriptionTitle, text: $viewModel.draft.description, axis: .vertical)
                }
            } footer: {
                if viewModel.validationErrors.contains(.descriptionTooLong) {
                    TextFieldLengthErrorView(
                        error: .descriptionTooLong,
                        textFieldLength: viewModel.draft.description.count,
                        maximumLength: EventDraftValidator.maximumDescriptionCharacterCount
                    )
                }
            }

            Section {
                Picker(selection: $viewModel.draft.isOccupied) {
                    Text(CalendarResourcesStrings.occupiedLabel)
                        .tag(true)
                    Text(CalendarResourcesStrings.availableLabel)
                        .tag(false)
                } label: {
                    Label {
                        Text(CalendarResourcesStrings.showAsLabel)
                    } icon: {
                        BouncyBriefcase(isOpened: !viewModel.draft.isOccupied)
                            .frame(width: 22, height: 22)
                    }
                    .labelStyle(.formLabel)
                }
                .tint(theme.color.contentTertiary)
                .pickerStyle(.menu)

                Picker(selection: $viewModel.draft.isPrivate) {
                    Text(CalendarResourcesStrings.publicLabel)
                        .tag(false)
                    Text(CalendarResourcesStrings.privateLabel)
                        .tag(true)
                } label: {
                    Label {
                        Text(CalendarResourcesStrings.visibilityLabel)
                    } icon: {
                        BouncyLock(isUnlocked: !viewModel.draft.isPrivate)
                            .frame(width: 22, height: 22)
                    }
                    .labelStyle(.formLabel)
                }
                .tint(theme.color.contentTertiary)
                .pickerStyle(.menu)
            }

            Section {
                EditableAlarmsView(alarms: $viewModel.draft.alarms, isAllDay: viewModel.draft.allDay)
            }

            if !viewModel.calendarSections.isEmpty {
                Section {
                    LabeledContent {
                        CalendarPicker(
                            calendarId: $viewModel.draft.calendarId,
                            sections: viewModel.calendarSections,
                            selectedCalendar: viewModel.selectedCalendar
                        )
                    } label: {
                        Label(CalendarResourcesStrings.sectionCalendarHeader, symbol: .calendar)
                            .labelStyle(.formLabel)
                    }
                }
            }
        }
        .disabled(isSaving)
        .onAppear {
            focusTitleIfNecessary()
        }
        .task {
            await viewModel.observeCalendars()
        }
        .task(id: viewModel.selectedCalendar?.id) {
            await viewModel.didChangeCalendar(calendarAccounts: calendarAccounts)
        }
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle(Text(viewModel.editionMode.navigationTitle))
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            if case .new = viewModel.editionMode {
                ToolbarItem(placement: .cancellationAction) {
                    if #available(iOS 26.0, *) {
                        Button(role: .close, action: requestDismissal)
                            .confirmationDialog(
                                CalendarResourcesStrings.discardEventChangesAlertTitle,
                                isPresented: $isShowingDiscardConfirmation,
                                titleVisibility: .visible
                            ) {
                                Button(
                                    CalendarResourcesStrings.buttonDiscardChanges,
                                    role: .destructive,
                                    action: dismiss.callAsFunction
                                )
                                Button(CoreUILocalizable.buttonCancel, role: .cancel) {}
                            }
                    } else {
                        Button(action: requestDismissal) {
                            Label(
                                CalendarResourcesStrings.closeLabel,
                                systemImage: "xmark"
                            )
                        }
                        .confirmationDialog(
                            CalendarResourcesStrings.discardEventChangesAlertTitle,
                            isPresented: $isShowingDiscardConfirmation,
                            titleVisibility: .visible
                        ) {
                            Button(
                                CalendarResourcesStrings.buttonDiscardChanges,
                                role: .destructive,
                                action: dismiss.callAsFunction
                            )
                            Button(CoreUILocalizable.buttonCancel, role: .cancel) {}
                        }
                    }
                }
            } else if isSheetRoot {
                CloseToolbarItem(action: dismiss.callAsFunction)
            }

            ToolbarItem(placement: .confirmationAction) {
                ConfirmationButton(action: didTapSave)
                    .disabled(isSaving || !viewModel.canSave)
                    .confirmationDialog(
                        CalendarResourcesStrings.editRecurringEventAlertTitle,
                        isPresented: $isShowingRecurrenceScope,
                        titleVisibility: .visible
                    ) {
                        if !viewModel.isRecurrenceEdited {
                            Button(CalendarResourcesStrings.buttonThisEvent) {
                                saveEvent(scope: .thisOccurrence)
                            }
                        }
                        Button(CalendarResourcesStrings.buttonThisAndFollowingEvents) {
                            saveEvent(scope: .thisAndFollowing)
                        }
                        Button(CalendarResourcesStrings.buttonAllEvents) {
                            saveEvent(scope: .allOccurrences)
                        }
                    }
            }
        }
        .sheet(isPresented: $isShowingCustomRecurrence) {
            NavigationStack {
                CustomRecurrenceView(
                    recurrence: viewModel.customRecurrenceToEdit(),
                    startDate: viewModel.draft.startDate,
                    calendar: viewModel.draft.recurrenceCalendar,
                    describe: viewModel.customRecurrenceDescription(for:),
                    onConfirm: viewModel.applyCustomRecurrence
                )
            }
        }
        .alert(error: $saveErrorMessage) {}
        .interactiveDismissDisabled(viewModel.isEdited || isSaving)
    }

    private func dateBinding(for pickerId: EventFormViewModel.DatePickerId) -> Binding<Date> {
        Binding(
            get: { viewModel.draft[keyPath: pickerId.dateKeyPath] },
            set: { viewModel.setDate($0, for: pickerId) }
        )
    }

    private func timeZoneBinding(for pickerId: EventFormViewModel.DatePickerId) -> Binding<Foundation.TimeZone> {
        Binding(
            get: { viewModel.draft[keyPath: pickerId.timeZoneKeyPath] ?? .current },
            set: { viewModel.setTimeZone($0, for: pickerId, calendar: calendar) }
        )
    }

    private func requestDismissal() {
        guard !isSaving else { return }

        if viewModel.isEdited {
            isShowingDiscardConfirmation = true
        } else {
            dismiss()
        }
    }

    private func didTapSave() {
        if case .editDraft(_, let editingEvent) = viewModel.editionMode, editingEvent.isOccurrence {
            isShowingRecurrenceScope = true
        } else {
            saveEvent(scope: .thisOccurrence)
        }
    }

    private func saveEvent(scope: RecurrenceScope) {
        let action: EventFormViewModel.EditFormAction
        switch viewModel.editionMode {
        case .new, .prefilled:
            action = .new
        case .editDraft(_, let editingEvent):
            action = .editDraft(occurrenceId: editingEvent.occurrenceId, scope: scope)
        }

        isSaving = true
        Task {
            do {
                try await viewModel.saveEvent(action: action)

                dismiss()
            } catch {
                saveErrorMessage = (error as? CalendarError) ?? CalendarError.unknown
            }
            isSaving = false
        }
    }

    private func focusTitleIfNecessary() {
        guard viewModel.editionMode.isCreation, !hasFocusedKeyboardOnce else {
            return
        }

        hasFocusedKeyboardOnce = true
        withAnimation {
            isTitleFocused = true
        }
    }
}

#Preview {
    VStack {}
        .sheet(isPresented: .constant(true)) {
            NavigationStack {
                EventFormView(editionMode: .new(selectedDate: Date()))
            }
        }
}
