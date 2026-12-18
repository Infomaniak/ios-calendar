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
import CalendarResources
import DesignSystem
import SwiftUI
import UIKit

public struct SidebarMiniCalendarView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.calendar) private var calendar

    @State private var isExpanded = true
    @State private var weekHeight: CGFloat = 0
    @State private var monthHeight: CGFloat = 0
    @State private var draggedHeight: CGFloat?

    @Binding private var selectedDate: Date

    private let spanLayout: MultipleDaysLayout?

    private var restingHeight: CGFloat {
        isExpanded ? monthHeight : weekHeight
    }

    private var datesHeight: CGFloat? {
        guard weekHeight > 0, monthHeight > weekHeight else { return nil }
        return draggedHeight ?? restingHeight
    }

    private var showsMonth: Bool {
        guard let draggedHeight else { return isExpanded }
        return draggedHeight >= weekHeight + DayCellView.maxHeight
    }

    public init(selectedDate: Binding<Date>, viewMode: CalendarViewMode? = nil) {
        _selectedDate = selectedDate
        spanLayout = viewMode?.spanLayout
    }

    public var body: some View {
        VStack(spacing: 0) {
            grabber
            DayOfWeekView()

            ZStack(alignment: .top) {
                MiniCalendarDatesView(displayMode: .week, spanLayout: spanLayout, selectedDate: $selectedDate)
                    .padding(.bottom, value: .mini)
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { weekHeight = $0 }
                    .animation(nil) { content in
                        content.opacity(showsMonth ? 0 : 1)
                    }
                    .allowsHitTesting(!isExpanded && draggedHeight == nil)
                    .accessibilityHidden(isExpanded)

                MiniCalendarDatesView(displayMode: .month, spanLayout: spanLayout, selectedDate: $selectedDate)
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { monthHeight = $0 }
                    .animation(nil) { content in
                        content.opacity(showsMonth ? 1 : 0)
                    }
                    .allowsHitTesting(isExpanded && draggedHeight == nil)
                    .accessibilityHidden(!isExpanded)
            }
            .frame(height: datesHeight, alignment: .top)
            .clipped()
            .contentShape(.rect)
        }
        .modifier(MiniCalendarEventDotsModifier(referenceDate: calendar.monthStart(for: selectedDate)))
    }

    private var grabber: some View {
        Button {
            settle(expanded: !isExpanded)
        } label: {
            Capsule()
                .fill(.secondary)
                .frame(width: 32, height: 4)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .gesture(CalendarGrabberPanGesture(action: handleDrag))
    }

    private func handleDrag(_ pan: UIPanGestureRecognizer) {
        guard weekHeight > 0, monthHeight > weekHeight else { return }

        let height = restingHeight - pan.translation(in: nil).y
        switch pan.state {
        case .began, .changed:
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                draggedHeight = min(max(height, weekHeight), monthHeight)
            }
        case .ended:
            // UIKit reports velocity per second; its scroll deceleration is per millisecond.
            let deceleration = UIScrollView.DecelerationRate.normal.rawValue
            let projectedDistance = pan.velocity(in: nil).y / 1000 * deceleration / (1 - deceleration)
            let midpoint = (monthHeight + weekHeight) / 2
            settle(expanded: height - projectedDistance > midpoint)
        case .cancelled, .failed:
            settle(expanded: isExpanded)
        default:
            break
        }
    }

    private func settle(expanded: Bool) {
        withAnimation(reduceMotion ? nil : .smooth) {
            isExpanded = expanded
            draggedHeight = nil
        }
    }

    private struct CalendarGrabberPanGesture: UIGestureRecognizerRepresentable {
        let action: (UIPanGestureRecognizer) -> Void

        func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
            let recognizer = UIPanGestureRecognizer()
            recognizer.maximumNumberOfTouches = 1
            return recognizer
        }

        func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
            action(recognizer)
        }
    }
}
