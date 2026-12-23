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
import CalendarCore
import CalendarCoreUI
import CalendarResources
import ESDSSymbols
import InfomaniakCoreUIResources
import SwiftUI
import UIKit

struct EventSelectionGesture: UIGestureRecognizerRepresentable {
    @Binding var isSelected: Bool

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var pressLocation: CGPoint?

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            return true
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator {
        return Coordinator()
    }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let location = recognizer.location(in: nil)
        switch recognizer.state {
        case .began:
            context.coordinator.pressLocation = location
            isSelected = true
        case .changed, .ended:
            guard let start = context.coordinator.pressLocation else { return }
            if hypot(location.x - start.x, location.y - start.y) > recognizer.allowableMovement {
                isSelected = false
                context.coordinator.pressLocation = nil
            }
        case .cancelled:
            isSelected = false
            context.coordinator.pressLocation = nil
        default:
            context.coordinator.pressLocation = nil
        }
    }
}

struct EventEditMenu: UIViewRepresentable {
    @Environment(\.calendarAccounts) private var calendarAccounts
    @Environment(EventInteractionModel.self) private var interaction

    let event: UIEventSummary
    @Binding var isSelected: Bool
    let onOpen: () -> Void
    let onShare: () -> Void

    func makeUIView(context: Context) -> AnchorView {
        return AnchorView()
    }

    func updateUIView(_ view: AnchorView, context: Context) {
        view.menu = makeMenu()
        view.onDismiss = { isSelected = false }
    }

    static func dismantleUIView(_ view: AnchorView, coordinator: ()) {
        view.onDismiss = nil
        view.editMenu.dismissMenu()
    }

    private func makeMenu() -> UIMenu {
        var primary = [
            UIAction(title: CalendarResourcesStrings.buttonDuplicate, image: ESDSSymbols.squaresStackedPlus.uiImage) { _ in
                interaction.duplicate(event)
            },
            UIAction(title: CoreUILocalizable.buttonCopy, image: ESDSSymbols.squaresStacked.uiImage) { _ in
                UIPasteboard.general.string = EventTransferItem(event: event).plainTextDescription
            }
        ]
        if event.canEdit {
            primary.append(UIAction(
                title: CalendarResourcesStrings.buttonDelete,
                image: ESDSSymbols.trash.uiImage,
                attributes: .destructive
            ) { _ in
                interaction.pendingDeletion = event
            })
        }

        let shortcuts = UIMenu(options: .displayInline, children: primary)
        shortcuts.preferredElementSize = .medium
        var actions: [UIMenuElement] = [shortcuts]
        if let myStatus = event.myStatus {
            let replies = [UIParticipationStatus.accepted, .tentative, .declined].map { status in
                UIAction(title: status.buttonTitle, image: status.icon.uiImage,
                         attributes: status == myStatus ? .disabled : []) { _ in
                    interaction.reply(status, to: event)
                }
            }
            actions.append(UIMenu(
                title: CalendarResourcesStrings.buttonRespond,
                image: ESDSSymbols.calendarCheck.uiImage,
                children: replies
            ))
        }
        actions.append(UIAction(title: CalendarResourcesStrings.openTitle, image: ESDSSymbols.eye.uiImage) { _ in
            onOpen()
        })
        if event.canEdit {
            actions.append(UIAction(title: CalendarResourcesStrings.editEventTitle, image: ESDSSymbols.pen.uiImage) { _ in
                interaction.edit(event, calendarAccounts: calendarAccounts)
            })
        }
        actions.append(UIAction(title: CalendarResourcesStrings.shareLabel, image: ESDSSymbols.share.uiImage) { _ in
            onShare()
        })
        return UIMenu(children: actions)
    }

    final class AnchorView: UIView, @MainActor UIEditMenuInteractionDelegate {
        lazy var editMenu = UIEditMenuInteraction(delegate: self)
        var menu: UIMenu?
        var onDismiss: (() -> Void)?

        override func layoutSubviews() {
            super.layoutSubviews()
            guard window != nil, !bounds.isEmpty, editMenu.view == nil else { return }
            addInteraction(editMenu)
            let configuration = UIEditMenuConfiguration(identifier: nil, sourcePoint: CGPoint(x: bounds.midX, y: bounds.minY))
            configuration.preferredArrowDirection = .down
            editMenu.presentEditMenu(with: configuration)
        }

        func editMenuInteraction(
            _ interaction: UIEditMenuInteraction,
            menuFor configuration: UIEditMenuConfiguration,
            suggestedActions: [UIMenuElement]
        ) -> UIMenu? {
            return menu
        }

        func editMenuInteraction(_ interaction: UIEditMenuInteraction,
                                 targetRectFor configuration: UIEditMenuConfiguration) -> CGRect {
            return bounds
        }

        func editMenuInteraction(
            _ interaction: UIEditMenuInteraction,
            willDismissMenuFor configuration: UIEditMenuConfiguration,
            animator: any UIEditMenuInteractionAnimating
        ) {
            onDismiss?()
        }
    }
}

struct EventShareView: UIViewControllerRepresentable {
    let event: UIEventSummary

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let provider = NSItemProvider()
        provider.register(EventTransferItem(event: event))
        return UIActivityViewController(activityItemsConfiguration: UIActivityItemsConfiguration(itemProviders: [provider]))
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
#endif
