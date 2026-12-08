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
    @Environment(\.esdsTheme) private var theme

    @State private var generationError: CalendarError?

    @Bindable var viewModel: EventFormViewModel

    private var isValid: Bool {
        EventDraftValidator().validateMeetRoomUrl(viewModel.draft.meetRoomUrl) == nil
    }

    private var textBinding: Binding<String> {
        Binding(
            get: { viewModel.draft.meetRoomUrl ?? "" },
            set: { viewModel.draft.meetRoomUrl = $0 }
        )
    }

    var body: some View {
        Group {
            if viewModel.draft.meetRoomUrl != nil {
                VStack(alignment: .leading, spacing: IKPadding.small) {
                    HStack(spacing: IKPadding.mini) {
                        ESDSSymbols.productKmeet.image
                            .font(.system(size: IKIconSize.large.rawValue))
                            .foregroundStyle(theme.color.contentSecondary)
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: IKPadding.micro) {
                            Text(CalendarResourcesStrings.kMeetMeeting)
                                .foregroundStyle(theme.color.contentPrimary)

                            TextField(CalendarResourcesStrings.kMeetMeeting, text: textBinding, axis: .vertical)
                                .keyboardType(.URL)
                                .textContentType(.URL)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .foregroundStyle(theme.color.contentSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Button(action: viewModel.removeMeetRoom) {
                            ESDSSymbols.circleCrossFilled.image
                                .font(.system(size: IKIconSize.large.rawValue))
                                .foregroundStyle(theme.color.contentSecondary)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(CalendarResourcesStrings.removeKMeetLabel)
                    }

                    if !isValid {
                        Text(CalendarResourcesStrings.invalidLinkError)
                            .font(.caption)
                            .foregroundStyle(theme.color.contentFeedbackError)
                    }
                }
            } else {
                Button(action: generateMeetRoom) {
                    HStack {
                        Label {
                            Text(CalendarResourcesStrings.kMeetMeeting)
                        } icon: {
                            ESDSSymbols.productKmeet.image
                        }
                        .labelStyle(.formLabel)
                        .frame(maxWidth: .infinity, alignment: .leading)

                        if viewModel.isGeneratingMeetRoom {
                            ProgressView()
                        }
                    }
                }
                .disabled(viewModel.isGeneratingMeetRoom || viewModel.draft.calendarId == nil)
            }
        }
        .animation(.default, value: viewModel.draft.meetRoomUrl == nil)
        .alert(error: $generationError) {}
    }

    private func generateMeetRoom() {
        Task {
            do {
                try await viewModel.generateMeetRoom()
            } catch {
                generationError = (error as? CalendarError) ?? .unknown
            }
        }
    }
}

#Preview {
    Form {
        KMeetRoomRowView(viewModel: EventFormViewModel(editionMode: .new(selectedDate: .now)))
    }
}
