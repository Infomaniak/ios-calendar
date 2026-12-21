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
import ESDSFoundation
import ESDSSymbols
import SwiftUI

struct KMeetRoomRowView: View {
    private static let animation = Animation.smooth(duration: 0.4)

    @Environment(\.esdsTheme) private var theme

    @State private var generationError: CalendarError?
    @State private var isGeneratingMeetRoom = false

    @Bindable var viewModel: EventFormViewModel

    var focusedField: FocusState<EventFormField?>.Binding

    private var text: Binding<String> {
        Binding(
            get: { viewModel.draft.meetRoomUrl ?? "" },
            set: { viewModel.draft.meetRoomUrl = $0 }
        )
    }

    private var hasMeetRoom: Bool {
        viewModel.draft.meetRoomUrl != nil
    }

    private var isValid: Bool {
        EventDraftValidator().validateMeetRoomUrl(viewModel.draft.meetRoomUrl) == nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: IKPadding.small) {
            HStack(spacing: IKPadding.mini) {
                ESDSSymbols.productKmeet.image
                    .font(.system(size: IKIconSize.large.rawValue))
                    .foregroundStyle(theme.color.contentSecondary)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: IKPadding.micro) {
                    Text(CalendarResourcesStrings.kMeetMeeting)
                        .foregroundStyle(theme.color.contentPrimary)

                    if viewModel.draft.meetRoomUrl != nil {
                        meetRoomURLField
                            .transition(.blurReplace)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                ZStack {
                    if isGeneratingMeetRoom {
                        ProgressView()
                            .transition(.blurReplace)
                    } else if hasMeetRoom {
                        removeButton
                            .transition(.blurReplace)
                    }
                }
            }
            .accessibilityHidden(!hasMeetRoom)

            if !isValid {
                Text(CalendarResourcesStrings.invalidLinkError)
                    .font(.caption)
                    .foregroundStyle(theme.color.contentFeedbackError)
            }
        }
        .background {
            if !hasMeetRoom {
                generateButton
            }
        }
        .animatedRowHeight(Self.animation)
        .alert(error: $generationError) {}
    }

    /// We hide the button behind the content rather than wrapping it, so the shared views keep their identity
    private var generateButton: some View {
        Button(action: generateMeetRoom) {
            Color.clear
        }
        .disabled(isGeneratingMeetRoom || viewModel.draft.calendarId == nil)
        .accessibilityLabel(CalendarResourcesStrings.kMeetMeeting)
    }

    private var removeButton: some View {
        Button {
            withAnimation(Self.animation) {
                viewModel.removeMeetRoom()
            }
        } label: {
            ESDSSymbols.cross.image
                .font(.system(size: IKIconSize.large.rawValue))
                .foregroundStyle(theme.color.contentSecondary)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(CalendarResourcesStrings.removeKMeetLabel)
    }

    private var meetRoomURLField: some View {
        TextField(CalendarResourcesStrings.kMeetMeeting, text: text, axis: .horizontal)
            .keyboardType(.URL)
            .textContentType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .focused(focusedField, equals: .meetRoom)
            .foregroundStyle(theme.color.contentSecondary)
    }

    private func generateMeetRoom() {
        guard let calendarId = viewModel.draft.calendarId, !isGeneratingMeetRoom else { return }

        withAnimation(Self.animation) {
            isGeneratingMeetRoom = true
        }
        Task {
            do {
                let meetRoomUrl = try await viewModel.generateMeetRoomUrl(calendarId: calendarId)
                withAnimation(Self.animation) {
                    viewModel.draft.meetRoomUrl = meetRoomUrl
                    isGeneratingMeetRoom = false
                }
            } catch {
                withAnimation(Self.animation) {
                    isGeneratingMeetRoom = false
                }

                generationError = (error as? CalendarError) ?? .unknown
            }
        }
    }
}

#Preview {
    @Previewable @FocusState var focusedField: EventFormField?

    Form {
        KMeetRoomRowView(viewModel: EventFormViewModel(editionMode: .new(selectedDate: .now)), focusedField: $focusedField)
    }
}
