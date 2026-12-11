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

import CalendarCoreUI
import CalendarEventDetailsView
import SwiftUI

extension EnvironmentValues {
    /// Shared by an event's details button and its context menu, so that both present the details from the same view.
    @Entry var eventDetailsSourceId: UUID?
}

struct EventDetailsPopoverButton<Label: View>: View {
    @Environment(\.eventDetailsSourceId) private var inheritedSourceId
    @Environment(MainViewState.self) private var mainViewState

    @State private var ownSourceId = UUID()

    let event: UIEventSummary
    @ViewBuilder let label: Label

    private var sourceId: UUID {
        return inheritedSourceId ?? ownSourceId
    }

    private var isPresented: Bool {
        return mainViewState.presentedEventSourceId == sourceId && mainViewState.presentedEvent?.id == event.id
    }

    private var presentedEvent: Binding<UIEventSummary?> {
        return Binding(
            get: {
                isPresented ? event : nil
            },
            set: { newValue in
                if newValue == nil && isPresented {
                    mainViewState.presentedEvent = nil
                    mainViewState.presentedEventSourceId = nil
                }
            }
        )
    }

    var body: some View {
        Button {
            mainViewState.presentedEvent = event
            mainViewState.presentedEventSourceId = sourceId
        } label: {
            label
        }
        .buttonStyle(.plain)
        .popover(item: presentedEvent) { event in
            OpenEventDetailsIntentView(occurrenceId: event.occurrenceId)
                .selfSizingPopover(idealWidth: 400)
        }
    }
}
