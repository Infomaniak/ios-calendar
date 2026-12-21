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
import InfomaniakCoreUIResources
import MultiplatformCalendar
import SwiftUI

extension View {
    func eventInteractionsHost() -> some View {
        modifier(EventInteractionsHostModifier())
    }
}

private struct EventInteractionsHostModifier: ViewModifier {
    @Environment(\.calendar) private var calendar
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.undoManager) private var undoManager

    @Environment(MainViewState.self) private var mainViewState

    @SceneStorage(SceneStorageKeys.selectedMode.rawValue)
    private var selectedMode = DefaultSceneValues.selectedMode

    @State private var interaction = EventInteractionModel()

    func body(content: Content) -> some View {
        content
            .environment(interaction)
            .onChange(of: selectedMode, initial: true) { _, selectedMode in
                interaction.trackingOrigin = selectedMode.matomoOrigin
                CalendarMatomoEvent.calendarView(selectedMode.matomoView).track()
            }
            .task {
                await interaction.observeWritableCalendars()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active {
                    interaction.cancelDrag()
                }
            }
            .onChange(of: undoManager, initial: true) { _, newUndoManager in
                interaction.undoManager = newUndoManager
            }
            .onChange(of: mainViewState.isShowingEventCreation, initial: true) { _, isShowing in
                guard isShowing else { return }
                mainViewState.isShowingEventCreation = false
                interaction.presentedFormTrackingOrigin = interaction.trackingOrigin
                interaction.presentedForm = .new(selectedDate: mainViewState.selectedDate)
            }
            .sheet(item: $interaction.presentedForm, onDismiss: interaction.cancelCreation) { editionMode in
                NavigationStack {
                    EventFormView(editionMode: editionMode, trackingOrigin: interaction.presentedFormTrackingOrigin)
                }
            }
            .alert(
                CalendarResourcesStrings.editRecurringEventAlertTitle,
                isPresented: isPresented($interaction.pendingMove, onDismiss: interaction.cancelPendingMove),
                presenting: interaction.pendingMove
            ) { pendingMove in
                Button(CalendarResourcesStrings.buttonThisEvent) {
                    interaction.commitMove(pendingMove, scope: .thisOccurrence, calendar: calendar)
                }
                Button(CalendarResourcesStrings.buttonThisAndFollowingEvents) {
                    interaction.commitMove(pendingMove, scope: .thisAndFollowing, calendar: calendar)
                }
                Button(CalendarResourcesStrings.buttonAllEvents) {
                    interaction.commitMove(pendingMove, scope: .allOccurrences, calendar: calendar)
                }
                Button(CoreUILocalizable.buttonCancel, role: .cancel) {}
            }
            .alert(
                interaction.pendingDeletion?.isRecurring == true
                    ? CalendarResourcesStrings.deleteRecurringEventAlertTitle
                    : CalendarResourcesStrings.deleteEventAlertTitle,
                isPresented: isPresented($interaction.pendingDeletion),
                presenting: interaction.pendingDeletion
            ) { event in
                Button(CalendarResourcesStrings.buttonDeleteEvent, role: .destructive) {
                    interaction.delete(event, scope: .thisOccurrence)
                }
                if event.isRecurring {
                    Button(CalendarResourcesStrings.buttonThisAndFollowingEvents, role: .destructive) {
                        interaction.delete(event, scope: .thisAndFollowing)
                    }
                    Button(CalendarResourcesStrings.buttonAllEvents, role: .destructive) {
                        interaction.delete(event, scope: .allOccurrences)
                    }
                }

                Button(CoreUILocalizable.buttonCancel, role: .cancel) {}
            }
            .alert(
                CalendarResourcesStrings.replyRecurringEventAlertTitle,
                isPresented: isPresented($interaction.pendingReply),
                presenting: interaction.pendingReply
            ) { pendingReply in
                Button(CalendarResourcesStrings.buttonThisEvent) {
                    interaction.reply(pendingReply.status, to: pendingReply.event, scope: .thisOccurrence)
                }
                Button(CalendarResourcesStrings.buttonAllEvents) {
                    interaction.reply(pendingReply.status, to: pendingReply.event, scope: .allOccurrences)
                }
                Button(CoreUILocalizable.buttonCancel, role: .cancel) {}
            }
            .alert(
                interaction.alert?.title ?? "",
                isPresented: isPresented($interaction.alert),
                presenting: interaction.alert
            ) { _ in
                Button(CalendarResourcesStrings.buttonConfirm) {}
            } message: { alert in
                Text(alert.message)
            }
            .sensoryFeedback(.selection, trigger: interaction.placeholder?.start) { oldValue, newValue in
                oldValue != nil && newValue != nil
            }
            .sensoryFeedback(.impact(weight: .medium), trigger: interaction.placeholder == nil) { _, isHidden in
                !isHidden
            }
    }

    private func isPresented<Item>(_ item: Binding<Item?>, onDismiss: (() -> Void)? = nil) -> Binding<Bool> {
        return Binding {
            item.wrappedValue != nil
        } set: { isPresented in
            guard !isPresented, item.wrappedValue != nil else { return }
            item.wrappedValue = nil
            onDismiss?()
        }
    }
}

private extension CalendarViewMode {
    var matomoView: CalendarMatomoEvent.CalendarView {
        switch self {
        case .day:
            .day
        case .threeDays, .week:
            .multiDays
        case .month:
            .month
        case .planning:
            .planning
        }
    }

    var matomoOrigin: CalendarMatomoEvent.ViewOrigin {
        switch self {
        case .day:
            .day
        case .threeDays, .week:
            .multiDays
        case .month:
            .month
        case .planning:
            .planning
        }
    }
}
