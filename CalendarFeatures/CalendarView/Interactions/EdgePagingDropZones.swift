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
import SwiftUI

extension View {
    /// While an event is moved, holding it near the leading or trailing edge pages `date` by one `component`.
    func edgePagingDropZones(component: Calendar.Component, date: Binding<Date>) -> some View {
        overlay {
            EdgePagingDropZones(component: component, date: date)
        }
    }
}

private struct EdgePagingDropZones: View {
    private static let zoneWidth: CGFloat = 28

    @Environment(\.calendar) private var calendar

    @Environment(EventInteractionModel.self) private var interaction

    @State private var pager = EdgePager()

    let component: Calendar.Component
    @Binding var date: Date

    var body: some View {
        if interaction.isDragging {
            HStack(spacing: 0) {
                zone(direction: -1)
                Spacer(minLength: 0)
                zone(direction: 1)
            }
            .onDisappear {
                pager.stop()
            }
        }
    }

    private func zone(direction: Int) -> some View {
        Color.clear
            .frame(width: Self.zoneWidth)
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
            .onDrop(
                of: [.infomaniakCalendarEvent],
                delegate: EdgePagingDropDelegate(interaction: interaction, pager: pager, calendar: calendar) {
                    page(by: direction)
                }
            )
    }

    private func page(by value: Int) {
        guard interaction.isDragging else { return }
        date = calendar.date(byAdding: component, value: value, to: date) ?? date
    }
}

@MainActor
private final class EdgePager {
    private static let pagingDelay = Duration.milliseconds(600)

    private var task: Task<Void, Never>?

    private(set) var hasPaged = false

    func start(onPage: @escaping () -> Void) {
        stop()
        task = Task {
            while !Task.isCancelled {
                guard await (try? Task.sleep(for: Self.pagingDelay)) != nil else { return }
                hasPaged = true
                onPage()
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        hasPaged = false
    }
}

private struct EdgePagingDropDelegate: EventDropDelegate {
    let interaction: EventInteractionModel
    let pager: EdgePager
    let calendar: Foundation.Calendar
    let onPage: () -> Void

    func hover(info: DropInfo) -> Bool {
        return interaction.keepMoveAlive()
    }

    func dropEntered(info: DropInfo) {
        guard hover(info: info) else { return }
        pager.start(onPage: onPage)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        _ = hover(info: info)
        return DropProposal(operation: pager.hasPaged ? .cancel : .move)
    }

    func dropExited(info: DropInfo) {
        pager.stop()
        interaction.hoverExited()
    }

    func performDrop(info: DropInfo) -> Bool {
        guard !pager.hasPaged else {
            dropExited(info: info)
            return false
        }

        pager.stop()
        interaction.drop(calendar: calendar)
        return true
    }
}
