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
    func animatedRowHeight(_ animation: Animation) -> some View {
        modifier(AnimatedRowHeightModifier(animation: animation))
    }
}

private struct AnimatedRowHeightModifier: ViewModifier {
    @State private var height: CGFloat?

    let animation: Animation

    func body(content: Content) -> some View {
        AnimatedHeightLayout(height: height) {
            content
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { newHeight in
                    guard height != nil else {
                        height = newHeight
                        return
                    }

                    withAnimation(animation) {
                        height = newHeight
                    }
                }
        }
        .clipped()
    }
}

private struct AnimatedHeightLayout: Layout {
    var height: CGFloat?

    var animatableData: CGFloat {
        get { height ?? 0 }
        set { height = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }

        let size = subview.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: size.width, height: height ?? size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }

        let contentProposal = ProposedViewSize(width: bounds.width, height: nil)
        let size = subview.sizeThatFits(contentProposal)
        subview.place(
            at: bounds.origin,
            anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: size.height)
        )
    }
}
