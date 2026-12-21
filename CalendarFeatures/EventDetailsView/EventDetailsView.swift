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
import DesignSystem
import ESDSFoundation
import ESDSSymbols
import InfomaniakDI
@preconcurrency import MultiplatformCalendar
import OSLog
import SwiftUI

public struct EventDetailsView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var selectedStatus: UIParticipationStatus?
    @State private var showNavigationTitle = false
    @State private var isNavigatingToAttendeesList = false

    @State private var isDeletingEvent = false
    @State private var isShowingDeleteConfirmationDialog = false
    @State private var isShowingDeleteError = false
    @State private var deleteErrorMessage = ""
    @State private var isLoadingEdit = false
    @State private var editedEventDraft: EventDraft?
    @State private var isShowingEditError = false
    @State private var editErrorMessage = ""
    @State private var isShowingReplyError = false
    @State private var replyErrorMessage = ""
    @State private var room: LocationRoom?

    @State private var hasBottomSafeArea = false

    private let event: UIEventDetails
    private let trackingOrigin: CalendarMatomoEvent.ViewOrigin?

    private var uniqueAttendees: [UIAttendee] {
        var seenEmails = Set<String>()

        return event.attendees.compactMap { attendee in
            guard seenEmails.insert(attendee.email).inserted else { return nil }

            if let selectedStatus, attendee.email == event.user?.email {
                return UIAttendee(attendee: attendee, status: selectedStatus)
            }

            return attendee
        }
    }

    private var hasLocationSection: Bool {
        event.kMeetLink != nil || event.location != nil
    }

    private var hasDescriptionSection: Bool {
        event.description?.isEmpty == false || !event.attachments.isEmpty
    }

    public init(event: UIEventDetails, trackingOrigin: CalendarMatomoEvent.ViewOrigin? = nil) {
        self.event = event
        self.trackingOrigin = trackingOrigin
        _selectedStatus = State(initialValue: event.user?.status)
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: IKPadding.small) {
                        EventTitleRow(
                            title: event.displayTitle,
                            eventColor: event.colors.sourceColor
                        )
                        .onScrollVisibilityChange(threshold: 0.5) { isVisible in
                            // onScrollVisibilityChange is broken for versions before iOS 27.0
                            if #available(iOS 27.0, *) {
                                withAnimation {
                                    showNavigationTitle = !isVisible
                                }
                            }
                        }

                        DayRow(event: event)
                    }
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)

                if !uniqueAttendees.isEmpty {
                    Section {
                        Button {
                            isNavigatingToAttendeesList = true
                        } label: {
                            EventAttendeesCell(attendees: uniqueAttendees)
                        }
                    }
                }

                if hasLocationSection {
                    Section {
                        if let kMeetLink = event.kMeetLink {
                            OpenLinkRow(
                                title: CalendarResourcesStrings.participateKMeetTitle,
                                buttonTitle: CalendarResourcesStrings.buttonJoin,
                                icon: .productKmeet,
                                linkURL: kMeetLink,
                                showLink: false
                            )
                        }

                        if let location = event.location {
                            switch location {
                            case .place(let text):
                                LocationRow(address: text)
                            case .room:
                                if let room {
                                    MeetingRoomView(roomTitle: room.name, roomFloor: room.floor, roomCapacity: room.capacity)
                                }
                            }
                        }
                    }
                }

                if hasDescriptionSection {
                    Section {
                        if let description = event.description, !description.isEmpty {
                            DescriptionRow(description: description)
                        }

                        ForEach(event.attachments) { attachment in
                            AttachmentRow(attachment: attachment)
                        }
                    }
                }

                Section {
                    StatusRow(text: event.timeBlocking.text, icon: event.timeBlocking.icon)
                    StatusRow(text: event.classification.text, icon: event.classification.icon)
                }

                if !event.alarms.isEmpty {
                    Section {
                        ForEach(event.alarms) { alarm in
                            AlarmRowView(alarm: alarm)
                        }
                    }
                }

                Section {
                    EventCalendarRow(event: event)
                }
            }
            .navigationDestination(isPresented: $isNavigatingToAttendeesList) {
                AttendeesListView(event: event)
            }
            .scrollBounceBehavior(.basedOnSize)
            .selfSizingPopoverContent()
            .closeToolbarItem(dismiss: dismiss)
            .toolbar {
                if #available(iOS 27.0, *) {
                    ToolbarItem(placement: .principal) {
                        Text(event.displayTitle)
                            .opacity(showNavigationTitle ? 1 : 0)
                    }
                }

                if event.canEdit {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            loadEditData()
                        } label: {
                            Label(CalendarResourcesStrings.editEventTitle, symbol: .pen)
                        }
                        .disabled(isLoadingEdit || isDeletingEvent)
                    }

                    ToolbarItem(placement: .destructiveAction) {
                        Button(role: .destructive) {
                            isShowingDeleteConfirmationDialog = true
                        } label: {
                            Label(CalendarResourcesStrings.buttonDelete, symbol: .trash)
                        }
                        .disabled(isDeletingEvent)
                        .confirmationDialog(
                            !event.isOccurrence
                                ? CalendarResourcesStrings.deleteEventAlertTitle
                                : CalendarResourcesStrings.deleteRecurringEventAlertTitle,
                            isPresented: $isShowingDeleteConfirmationDialog,
                            titleVisibility: .visible
                        ) {
                            Button(role: .destructive) {
                                deleteEvent(scope: .thisOccurrence)
                            } label: {
                                Text(event.isOccurrence
                                    ? CalendarResourcesStrings.buttonThisEvent
                                    : CalendarResourcesStrings.buttonDelete)
                            }

                            if event.isOccurrence {
                                Button(role: .destructive) {
                                    deleteEvent(scope: .thisAndFollowing)
                                } label: {
                                    Text(CalendarResourcesStrings.buttonThisAndFollowingEvents)
                                }

                                Button(role: .destructive) {
                                    deleteEvent(scope: .allOccurrences)
                                } label: {
                                    Text(CalendarResourcesStrings.buttonAllEvents)
                                }
                            }
                        }
                    }
                }
            }
            .alert(CalendarResourcesStrings.deleteEventErrorTitle, isPresented: $isShowingDeleteError) {
                Button(CalendarResourcesStrings.buttonConfirm) {}
            } message: {
                Text(deleteErrorMessage)
            }
            .alert(CalendarResourcesStrings.editEventTitle, isPresented: $isShowingEditError) {
                Button(CalendarResourcesStrings.buttonConfirm) {}
            } message: {
                Text(editErrorMessage)
            }
            .alert(CalendarResourcesStrings.replyEventErrorTitle, isPresented: $isShowingReplyError) {
                Button(CalendarResourcesStrings.buttonConfirm) {}
            } message: {
                Text(replyErrorMessage)
            }
            .navigationDestination(item: $editedEventDraft) { editedEventDraft in
                EventFormView(
                    editionMode: .editDraft(draft: editedEventDraft, editingEvent: event),
                    trackingOrigin: trackingOrigin
                )
            }
            .onChange(of: event.user?.status) { _, newStatus in
                selectedStatus = newStatus
            }
            .task(id: event.location) {
                await observeRoom()
            }
            .navigationBarTitleDisplayMode(.inline)
            .contentMargins(.top, 0, for: .scrollContent)
            .safeAreaInset(edge: .bottom) {
                if selectedStatus != nil {
                    HStack(spacing: IKPadding.medium) {
                        ForEach([UIParticipationStatus.accepted, .tentative, .declined], id: \.self) { answer in
                            AnswerButton(
                                shouldShowDialog: event.isOccurrence,
                                answer: answer,
                                isSelected: selectedStatus == answer
                            ) { scope in
                                updateParticipationStatus(to: answer, scope: scope)
                            }
                            .padding(.bottom, hasBottomSafeArea ? 0 : IKPadding.medium)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .onGeometryChange(for: Bool.self) { proxy in
                proxy.safeAreaInsets.bottom > 0
            } action: { hasSafeArea in
                hasBottomSafeArea = hasSafeArea
            }
        }
    }

    private func observeRoom() async {
        room = nil
        guard case .room(let uuid) = event.location else { return }

        @InjectService var calendarSDK: CalendarCoreGraph
        for await resource in calendarSDK.calendarBookableResourcesManager.observeResource(
            calendarId: event.calendarId,
            uuid: uuid
        ) {
            guard !Task.isCancelled else { return }
            if let resource {
                room = LocationRoom(resource: resource)
            } else {
                room = nil
            }
        }
    }

    private func loadEditData() {
        isLoadingEdit = true
        Task {
            do {
                @InjectService var calendarSDK: CalendarCoreGraph
                let (occurrence, editData) = try await calendarSDK.calendarManager
                    .getOccurrenceAndEditData(occurrenceId: event.occurrenceId)
                editedEventDraft = EventDraft(event: occurrence, editData: editData)
            } catch {
                Logger.view.error("Failed to load event edit data: \(error.localizedDescription)")
                editErrorMessage = error.localizedDescription
                isShowingEditError = true
            }
            isLoadingEdit = false
        }
    }

    private func updateParticipationStatus(to status: UIParticipationStatus, scope: RecurrenceScope) {
        guard let reply = status.reply else { return }

        let previousStatus = selectedStatus
        selectedStatus = status

        Task {
            do {
                try await UpdateParticipationStatusUseCase().execute(
                    reply: reply,
                    occurrenceId: event.occurrenceId,
                    scope: scope
                )
            } catch {
                Logger.view.error("Failed to update participation status: \(error.localizedDescription)")
                replyErrorMessage = error.localizedDescription
                isShowingReplyError = true
                selectedStatus = previousStatus
            }
        }
    }

    private func deleteEvent(scope: RecurrenceScope) {
        isDeletingEvent = true

        Task {
            do {
                try await DeleteEventUseCase().execute(occurrenceId: event.occurrenceId, scope: scope)
                if let trackingOrigin {
                    CalendarMatomoEvent.eventAction(origin: trackingOrigin, action: .delete).track()
                }
                dismiss()
            } catch {
                Logger.view.error("Failed to delete event: \(error.localizedDescription)")
                deleteErrorMessage = error.localizedDescription
                isShowingDeleteError = true
            }
            isDeletingEvent = false
        }
    }
}

#Preview {
    EventDetailsView(event: UIEventDetails.preview)
}
