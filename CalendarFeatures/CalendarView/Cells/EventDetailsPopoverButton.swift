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
import DesignSystem
import SwiftUI

struct EventDetailsPopoverButton<Label: View>: View {
    enum Placement: Equatable {
        case planning
        case timeline(pointsPerHour: CGFloat)
        case allDay
        case month
    }

    @Environment(MainViewState.self) private var mainViewState
    @Environment(EventInteractionModel.self) private var interaction

    @State private var isPresenting = false
    @State private var isSelected = false
    @State private var isSharing = false

    let event: UIEventSummary
    let placement: Placement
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
        eventButton
            .popover(item: presentedEvent) { event in
                OpenEventDetailsIntentView(occurrenceId: event.occurrenceId)
                    .selfSizingPopover(idealWidth: 400)
            }
            .onChange(of: mainViewState.presentedEvent?.id) { _, newId in
                if newId != event.id {
                    isPresenting = false
                }
            }
    }

    @ViewBuilder
    private var eventButton: some View {
        #if canImport(UIKit) && !targetEnvironment(macCatalyst)
        selectableEvent
            .contentShape(.rect)
            .onTapGesture(perform: present)
            .accessibilityAddTraits(.isButton)
            .overlay {
                if isSelected {
                    selectedEvent
                }
                if case .timeline(let pointsPerHour) = placement, event.canEdit, !event.isAllDay,
                   isSelected || interaction.resizingEventId == event.id {
                    EventResizeHandlesView(event: event, pointsPerHour: pointsPerHour, isSelected: $isSelected)
                }
            }
            .zIndex(isSelected ? 1 : 0)
            .sensoryFeedback(.selection, trigger: isSelected) { _, selected in selected }
            .popover(isPresented: $isSharing) {
                EventShareView(event: event)
            }
            .accessibilityActions {
                EventQuickActionsMenu(event: event, onOpen: present)
            }
            .onDisappear { isSelected = false }
        #else
        Button(action: present) {
            if placement == .planning {
                label
            } else {
                label.eventDraggable(event, isSelected: .constant(false))
            }
        }
        .buttonStyle(.plain)
        .eventContextMenu(event, onOpen: present)
        #endif
    }

    #if canImport(UIKit)
    @ViewBuilder
    private var selectableEvent: some View {
        if placement == .planning {
            label.gesture(EventSelectionGesture(isSelected: $isSelected))
        } else {
            label.eventDraggable(event, isSelected: $isSelected)
        }
    }

    private var selectedEvent: some View {
        label
            .overlay {
                RoundedRectangle(cornerRadius: IKRadius.medium)
                    .strokeBorder(event.colors.sourceColor, lineWidth: 2)
            }
            .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
            .background {
                EventEditMenu(event: event, isSelected: $isSelected, onOpen: present) {
                    isSharing = true
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { oldFrame, newFrame in
                if oldFrame != newFrame {
                    isSelected = false
                }
            }
    }

    #endif

    private func present() {
        isPresenting = true
        mainViewState.presentedEvent = event
    }
}
