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
import CalendarResources
import DesignSystem
import ESDSSymbols
import SwiftUI

extension View {
    func eventQuickActions(_ event: UIEventSummary) -> some View {
        eventDraggable(event).eventContextMenu(event)
    }

    func eventDraggable(_ event: UIEventSummary) -> some View {
        modifier(EventDragSourceModifier(event: event))
    }

    func eventContextMenu(_ event: UIEventSummary) -> some View {
        modifier(EventContextMenuModifier(event: event))
    }
}

protocol EventDropDelegate: DropDelegate {
    var interaction: EventInteractionModel { get }
    var calendar: Foundation.Calendar { get }

    /// Moves the placeholder to the hovered location and returns whether the event can be dropped there.
    func hover(info: DropInfo) -> Bool
}

extension EventDropDelegate {
    func validateDrop(info: DropInfo) -> Bool {
        return info.hasItemsConforming(to: [.infomaniakCalendarEvent])
    }

    func dropEntered(info: DropInfo) {
        _ = hover(info: info)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        return DropProposal(operation: hover(info: info) ? .move : .forbidden)
    }

    func dropExited(info: DropInfo) {
        interaction.hoverExited()
    }

    func performDrop(info: DropInfo) -> Bool {
        interaction.drop(calendar: calendar)
        return true
    }
}

private struct EventDragSourceModifier: ViewModifier {
    @Environment(EventInteractionModel.self) private var interaction

    let event: UIEventSummary

    private var isMovingEvent: Bool {
        return interaction.movingOccurrenceId == event.occurrenceId
    }

    func body(content: Content) -> some View {
        content
            .opacity(isMovingEvent ? 0.4 : 1)
            .draggable(EventDragTracker.begin(event)) {
                EventPreviewCardView(event: event, style: .drag)
                    .contentShape(.dragPreview, .rect(cornerRadius: IKRadius.medium))
            }
    }
}

private struct EventContextMenuModifier: ViewModifier {
    @State private var sourceId = UUID()

    let event: UIEventSummary

    func body(content: Content) -> some View {
        content
            .environment(\.eventDetailsSourceId, sourceId)
            .contentShape(.contextMenuPreview, .rect(cornerRadius: IKRadius.medium))
            .contextMenu {
                EventQuickActionsMenu(event: event, sourceId: sourceId)
            } preview: {
                EventPreviewCardView(event: event, style: .contextMenu)
            }
    }
}

struct EventQuickActionsMenu: View {
    @Environment(\.calendarAccounts) private var calendarAccounts

    @Environment(MainViewState.self) private var mainViewState
    @Environment(EventInteractionModel.self) private var interaction

    let event: UIEventSummary
    let sourceId: UUID

    var body: some View {
        Section {
            Button {
                mainViewState.presentedEvent = event
                mainViewState.presentedEventSourceId = sourceId
            } label: {
                Label(CalendarResourcesStrings.openTitle, symbol: .eye)
            }

            if event.canEdit {
                Button {
                    interaction.edit(event, calendarAccounts: calendarAccounts)
                } label: {
                    Label(CalendarResourcesStrings.editEventTitle, symbol: .pen)
                }
            }

            Button {
                interaction.duplicate(event)
            } label: {
                Label(CalendarResourcesStrings.buttonDuplicate, symbol: .squaresStackedPlus)
            }
        }

        Section {
            ShareLink(item: EventTransferItem(event: event), preview: SharePreview(event.title)) {
                Label(CalendarResourcesStrings.shareLabel, symbol: .share)
            }
        }

        if event.myStatus != nil {
            Menu {
                ForEach([UIParticipationStatus.accepted, .tentative, .declined], id: \.self) { status in
                    Button {
                        interaction.reply(status, to: event)
                    } label: {
                        Label(status.buttonTitle, symbol: status.icon)
                    }
                    .disabled(event.myStatus == status)
                }
            } label: {
                Label(CalendarResourcesStrings.buttonRespond, symbol: .calendarCheck)
            }
        }

        if event.canEdit {
            Section {
                Button(role: .destructive) {
                    interaction.pendingDeletion = event
                } label: {
                    Label(CalendarResourcesStrings.buttonDeleteEvent, symbol: .trash)
                }
            }
        }
    }
}
