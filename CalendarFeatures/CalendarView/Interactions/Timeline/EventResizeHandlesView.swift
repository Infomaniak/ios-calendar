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

#if canImport(UIKit)
import CalendarCoreUI
import DesignSystem
import SwiftUI
import UIKit

struct EventResizeHandlesView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.timelineAutoScroller) private var autoScroller
    @Environment(EventInteractionModel.self) private var interaction

    let event: UIEventSummary
    let pointsPerHour: CGFloat
    @Binding var isSelected: Bool

    var body: some View {
        EventResizeDotsView(
            showsStart: event.displayStartDate == event.startDate,
            showsEnd: event.displayEndDate == event.endDate
        ) { edge in
            // Keep the recognizer mounted while the grid draws the moving dots.
            EventResizeDotView(color: event.colors.sourceColor)
                .opacity(isSelected ? 1 : 0)
                .frame(width: 44, height: 44)
                .contentShape(.circle)
                .gesture(EventResizeGesture(
                    interaction: interaction,
                    event: event,
                    edge: edge,
                    pointsPerHour: pointsPerHour,
                    calendar: calendar,
                    autoScroller: autoScroller,
                    isSelected: $isSelected
                ))
        }
        .accessibilityHidden(true)
        .onDisappear {
            if interaction.resizingEventId == event.id {
                autoScroller?.stop()
                interaction.cancelDrag()
            }
        }
    }
}

struct EventResizeDotsView<Dot: View>: View {
    let showsStart: Bool
    let showsEnd: Bool
    @ViewBuilder let dot: (EventInteractionModel.ResizeEdge) -> Dot

    var body: some View {
        GeometryReader { proxy in
            let inset = min(IKPadding.large, proxy.size.width / 4)
            if showsStart {
                dot(.start).position(x: proxy.size.width - inset, y: 0)
            }
            if showsEnd {
                dot(.end).position(x: inset, y: proxy.size.height)
            }
        }
    }
}

struct EventResizeDotView: View {
    let color: Color

    var body: some View {
        Circle()
            .fill(.background)
            .strokeBorder(color, lineWidth: 3)
            .frame(width: IKIconSize.small.rawValue, height: IKIconSize.small.rawValue)
    }
}

private struct EventResizeGesture: UIGestureRecognizerRepresentable {
    let interaction: EventInteractionModel
    let event: UIEventSummary
    let edge: EventInteractionModel.ResizeEdge
    let pointsPerHour: CGFloat
    let calendar: Calendar
    let autoScroller: TimelineAutoScroller?
    @Binding var isSelected: Bool

    final class Coordinator {
        var origin: CGFloat?
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = 0
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let y = context.converter.location(in: CreationPage.coordinateSpace).y
        if recognizer.state == .began {
            guard interaction.beginResize(event, edge: edge) else { return }
            context.coordinator.origin = y
            isSelected = false
            return
        }

        guard let origin = context.coordinator.origin, interaction.resizingEventId == event.id else { return }
        switch recognizer.state {
        case .changed:
            updateResize(y - origin)
            autoScroller?.update(eventLayerY: y) { newY in
                updateResize(newY - origin)
            }
        case .ended:
            autoScroller?.stop()
            updateResize(y - origin)
            interaction.endResize(calendar: calendar)
        case .cancelled:
            autoScroller?.stop()
            interaction.cancelDrag()
        default:
            break
        }
    }

    private func updateResize(_ translation: CGFloat) {
        interaction.updateResize(by: translation / pointsPerHour * 3600, calendar: calendar)
    }
}
#endif
