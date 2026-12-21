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
import InfomaniakCoreUIResources
import MapKit
import SwiftUI
import UIKit

public struct LocationRow: View {
    @Environment(\.openURL) private var openURL

    @State private var coordinate: CLLocationCoordinate2D?

    static let mapSize: CGFloat = 92

    let address: String

    private func openInMaps() {
        guard let url = AppleMapsHelper().addressURL(address) else { return }
        CalendarMatomoEvent.eventDetails(.openLocation).track()
        openURL(url)
    }

    public var body: some View {
        Button {
            openInMaps()
        } label: {
            HStack(spacing: IKPadding.mini) {
                Label(address, symbol: .mapPin)
                    .labelStyle(.formLabel)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .multilineTextAlignment(.leading)

                if let coordinate {
                    Map(
                        initialPosition: .region(
                            MKCoordinateRegion(
                                center: coordinate,
                                latitudinalMeters: 600,
                                longitudinalMeters: 600
                            )
                        ),
                        interactionModes: []
                    ) {
                        Marker("", coordinate: coordinate)
                    }
                    .frame(width: Self.mapSize, height: Self.mapSize)
                    .mapPreviewClipShape()
                    .allowsHitTesting(false)
                }
            }
        }
        .contextMenu {
            Button {
                UIPasteboard.general.string = address
            } label: {
                Label(CoreUILocalizable.buttonCopy, symbol: .clipboardArrowLeft)
            }
            ShareLink(item: address) {
                Label(CalendarResourcesStrings.openInLabel, symbol: .squareArrowOutUpRight)
            }
        }
        .task {
            coordinate = await AppleMapsHelper().geocode(address)
        }
    }
}

private extension View {
    @ViewBuilder
    func mapPreviewClipShape() -> some View {
        if #available(iOS 26.0, *) {
            clipShape(ConcentricRectangle(corners: .concentric, isUniform: true))
        } else {
            clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }
}
