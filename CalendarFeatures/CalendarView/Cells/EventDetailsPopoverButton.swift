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
import CalendarEventDetailsView
import SwiftUI

struct EventDetailsPopoverButton<Label: View>: View {
    @Environment(MainViewState.self) private var mainViewState
    @Environment(EventInteractionModel.self) private var interaction

    @State private var isPresenting = false

    let event: UIEventSummary
    var hasContextMenu = false
    @ViewBuilder let label: Label

    private var presentedEvent: Binding<UIEventSummary?> {
        return Binding(
            get: {
                isPresenting && mainViewState.presentedEvent?.id == event.id ? event : nil
            },
            set: { newValue in
                guard newValue == nil, isPresenting else { return }
                isPresenting = false
                if mainViewState.presentedEvent?.id == event.id {
                    mainViewState.presentedEvent = nil
                }
            }
        )
    }

    var body: some View {
        if hasContextMenu {
            popoverButton
                .eventContextMenu(event, onOpen: present)
        } else {
            popoverButton
        }
    }

    private var popoverButton: some View {
        Button(action: present) {
            label
        }
        .buttonStyle(.plain)
        .popover(item: presentedEvent) { event in
            OpenEventDetailsIntentView(occurrenceId: event.occurrenceId, trackingOrigin: interaction.trackingOrigin)
                .selfSizingPopover(idealWidth: 400)
        }
        .onChange(of: mainViewState.presentedEvent?.id) { _, newId in
            if newId != event.id {
                isPresenting = false
            }
        }
    }

    private func present() {
        CalendarMatomoEvent.eventAction(origin: interaction.trackingOrigin, action: .open).track()
        isPresenting = true
        mainViewState.presentedEvent = event
    }
}
