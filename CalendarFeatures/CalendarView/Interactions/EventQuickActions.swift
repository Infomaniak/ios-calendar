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
import CalendarResources
import DesignSystem
import ESDSSymbols
import SwiftUI

extension View {
    func eventDraggable(_ event: UIEventSummary, isSelected: Binding<Bool>) -> some View {
        modifier(EventDragSourceModifier(event: event, isSelected: isSelected))
    }

    func eventContextMenu(_ event: UIEventSummary, onOpen: @escaping () -> Void) -> some View {
        modifier(EventContextMenuModifier(event: event, onOpen: onOpen))
    }
}

protocol EventDropDelegate: DropDelegate {
    var interaction: EventInteractionModel { get }
    var calendar: Foundation.Calendar { get }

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

#if canImport(UIKit)
import UIKit

/// A system drag delays long-press recognizers until release. Select on lift instead.
private struct EventDragSource: UIViewRepresentable {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.timeZone) private var timeZone
    @Environment(EventInteractionModel.self) private var interaction

    let event: UIEventSummary
    @Binding var isSelected: Bool

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        let drag = UIDragInteraction(delegate: context.coordinator)
        drag.isEnabled = true
        view.addInteraction(drag)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.source = self
    }

    func makeCoordinator() -> Coordinator {
        return Coordinator(source: self)
    }

    private func dragPreview() -> UIDragPreview? {
        let card = EventPreviewCardView(event: event, style: .drag)
            .environment(\.colorScheme, colorScheme)
            .environment(\.dynamicTypeSize, dynamicTypeSize)
            .environment(\.timeZone, timeZone)
        let renderer = ImageRenderer(content: card)
        renderer.scale = displayScale
        guard let image = renderer.uiImage else { return nil }

        let view = UIImageView(image: image)
        let parameters = UIDragPreviewParameters()
        parameters.backgroundColor = .clear
        parameters.visiblePath = UIBezierPath(roundedRect: view.bounds, cornerRadius: IKRadius.medium)
        return UIDragPreview(view: view, parameters: parameters)
    }

    final class Coordinator: NSObject, UIDragInteractionDelegate {
        var source: EventDragSource
        private var drag: EventDragSession?

        init(source: EventDragSource) {
            self.source = source
        }

        func dragInteraction(_ interaction: UIDragInteraction, itemsForBeginning session: any UIDragSession) -> [UIDragItem] {
            guard let view = interaction.view else { return [] }
            let drag = EventDragSession(
                event: source.event,
                size: view.bounds.size,
                grabPoint: session.location(in: view),
                card: source.dragPreview()
            )
            self.drag = drag
            // Paging can remove the source cell before the drag ends.
            session.localContext = self
            return [drag.item]
        }

        func dragInteraction(_ interaction: UIDragInteraction, previewForLifting item: UIDragItem,
                             session: any UIDragSession) -> UITargetedDragPreview? {
            // UIKit needs a lift preview to show the card later, but the selection draws the lift.
            guard let view = interaction.view else { return nil }
            let parameters = UIDragPreviewParameters()
            parameters.backgroundColor = .clear
            parameters.shadowPath = UIBezierPath()
            return UITargetedDragPreview(view: view, parameters: parameters)
        }

        func dragInteraction(_ interaction: UIDragInteraction, willAnimateLiftWith animator: any UIDragAnimating,
                             session: any UIDragSession) {
            source.isSelected = true
        }

        func dragInteraction(_ interaction: UIDragInteraction, sessionWillBegin session: any UIDragSession) {
            source.isSelected = false
            source.interaction.dragSession = drag
            updatePreview(session)
        }

        func dragInteraction(_ interaction: UIDragInteraction, sessionDidMove session: any UIDragSession) {
            updatePreview(session)
        }

        private func updatePreview(_ session: any UIDragSession) {
            let surface = source.interaction.dragSurface
            guard let layer = surface.layer, layer.window?.windowScene?.activationState == .foregroundActive else {
                drag?.leaveCalendar()
                return
            }
            drag?.update(location: session.location(in: layer), in: surface)
        }

        func dragInteraction(_ interaction: UIDragInteraction, session: any UIDragSession,
                             didEndWith operation: UIDropOperation) {
            guard let drag, session.items.first === drag.item else { return }
            self.drag = nil
            guard source.interaction.dragSession === drag else { return }
            source.interaction.dragSession = nil
            source.interaction.cancelDrag()
        }
    }
}

@MainActor
@Observable
final class EventDragSession {
    let item: UIDragItem
    let placeholder: EventPlaceholder
    private var location: CGPoint?
    private(set) var isOverAllDay = false

    private let event: UIEventSummary
    private let sourceSize: CGSize
    private let anchor: UnitPoint
    private let card: UIDragPreview?

    init(event: UIEventSummary, size: CGSize, grabPoint: CGPoint, card: UIDragPreview?) {
        self.event = event
        self.card = card
        sourceSize = size
        anchor = UnitPoint(x: grabPoint.x / max(size.width, 1), y: grabPoint.y / max(size.height, 1))
        placeholder = EventPlaceholder(
            moving: event,
            isAllDay: event.isAllDay,
            start: event.displayStartDate,
            end: event.displayEndDate
        )
        let provider = NSItemProvider()
        provider.register(EventTransferItem(event: event))
        item = UIDragItem(itemProvider: provider)
        item.previewProvider = { card }
    }

    func update(location: CGPoint, in surface: EventDragSurface) {
        guard let region = surface.region(at: location) else {
            leaveCalendar()
            return
        }
        if self.location == nil {
            _ = EventDragTracker.begin(event)
            // A nil provider restores UIKit's default preview. A provider returning nil hides it.
            item.previewProvider = { nil }
        }
        isOverAllDay = region == .allDay
        self.location = location
    }

    func frame(in metrics: EventDragMetrics) -> CGRect? {
        guard let location else { return nil }
        let size: CGSize
        if let timeline = metrics.timeline, timeline.width > 0, !isOverAllDay {
            let duration = event.isAllDay
                ? UserDefaults.shared.defaultEventDuration.timeInterval
                : placeholder.end.timeIntervalSince(placeholder.start)
            let height = TimelineEventLayout.preferredHeight(
                duration: duration,
                pointsPerHour: timeline.pointsPerHour
            )
            size = CGSize(width: timeline.width, height: height)
        } else if let compactSize = metrics.compactSize, compactSize.width > 0 {
            size = compactSize
        } else {
            size = sourceSize
        }
        let origin = CGPoint(x: location.x - anchor.x * size.width, y: location.y - anchor.y * size.height)
        return CGRect(origin: origin, size: size)
    }

    func leaveCalendar() {
        guard location != nil else { return }
        location = nil
        item.previewProvider = { [card] in card }
    }
}

#endif

private struct EventDragSourceModifier: ViewModifier {
    @Environment(EventInteractionModel.self) private var interaction

    let event: UIEventSummary
    @Binding var isSelected: Bool

    private var isMovingEvent: Bool {
        return interaction.movingOccurrenceId == event.occurrenceId
    }

    func body(content: Content) -> some View {
        content
            .opacity(isMovingEvent ? 0.4 : 1)
        #if canImport(UIKit)
            .overlay {
                EventDragSource(event: event, isSelected: $isSelected)
            }
        #else
            .draggable(EventDragTracker.begin(event)) {
                EventPreviewCardView(event: event, style: .drag)
                    .contentShape(.dragPreview, .rect(cornerRadius: IKRadius.medium))
            }
        #endif
    }
}

private struct EventContextMenuModifier: ViewModifier {
    let event: UIEventSummary
    let onOpen: () -> Void

    func body(content: Content) -> some View {
        content
            .contentShape(.contextMenuPreview, .rect(cornerRadius: IKRadius.medium))
            .contextMenu {
                EventQuickActionsMenu(event: event, onOpen: onOpen)
            } preview: {
                EventPreviewCardView(event: event, style: .contextMenu)
            }
    }
}

struct EventQuickActionsMenu: View {
    @Environment(\.calendarAccounts) private var calendarAccounts

    @Environment(EventInteractionModel.self) private var interaction

    let event: UIEventSummary
    let onOpen: () -> Void

    var body: some View {
        Section {
            Button(action: onOpen) {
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
