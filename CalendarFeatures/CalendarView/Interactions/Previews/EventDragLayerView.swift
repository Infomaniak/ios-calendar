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

import SwiftUI

extension View {
    func eventDragLayer() -> some View {
        #if canImport(UIKit)
        overlayPreferenceValue(EventDragMetrics.self) { metrics in
            EventDragLayerView(metrics: metrics)
                .allowsHitTesting(false)
        }
        #else
        self
        #endif
    }
}

#if canImport(UIKit)
import UIKit

extension View {
    func eventDragMetrics(_ metrics: @escaping (CGFloat) -> EventDragMetrics) -> some View {
        background {
            GeometryReader { proxy in
                Color.clear.preference(key: EventDragMetrics.self, value: metrics(proxy.size.width))
            }
        }
    }
}

struct EventDragMetrics: PreferenceKey, Equatable {
    struct Timeline: Equatable {
        let width: CGFloat
        let pointsPerHour: CGFloat
    }

    var timeline: Timeline?
    var compactSize: CGSize?

    static var defaultValue: Self {
        Self()
    }

    static func reduce(value: inout Self, nextValue: () -> Self) {
        let next = nextValue()
        value.timeline = next.timeline ?? value.timeline
        value.compactSize = next.compactSize ?? value.compactSize
    }
}

/// The all-day rows are hosted in the header, separately from the scrolling grid.
@MainActor
final class EventDragSurface {
    enum Region {
        case grid
        case allDay
    }

    weak var layer: UIView?
    weak var grid: UIView?
    weak var allDay: UIView?

    func region(at point: CGPoint) -> Region? {
        guard let layer, layer.bounds.contains(point) else { return nil }
        if contains(point, in: allDay) { return .allDay }
        return contains(point, in: grid) ? .grid : nil
    }

    private func contains(_ point: CGPoint, in region: UIView?) -> Bool {
        guard let layer, let region, region.window === layer.window else { return false }
        return region.bounds.contains(region.convert(point, from: layer))
    }
}

struct EventDragRegion: UIViewRepresentable {
    @Environment(EventInteractionModel.self) private var interaction

    let region: ReferenceWritableKeyPath<EventDragSurface, UIView?>

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        interaction.dragSurface[keyPath: region] = view
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {}
}

private struct EventDragLayerView: View {
    @Environment(EventInteractionModel.self) private var interaction

    let metrics: EventDragMetrics

    var body: some View {
        EventDragRegion(region: \.layer)
            .overlay(alignment: .topLeading) {
                if let drag = interaction.dragSession, !interaction.isCommittingMove, let frame = drag.frame(in: metrics) {
                    Group {
                        if metrics.timeline != nil, !drag.isOverAllDay {
                            let timelinePlaceholder = interaction.timelineDropDay == nil ? nil : interaction.placeholder
                            DayEventView(placeholder: timelinePlaceholder ?? drag.placeholder, height: frame.height)
                                .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
                        } else {
                            EventPlaceholderView(placeholder: drag.placeholder)
                        }
                    }
                    .frame(width: frame.width, height: frame.height)
                    .position(x: frame.midX, y: frame.midY)
                }
            }
    }
}
#endif
