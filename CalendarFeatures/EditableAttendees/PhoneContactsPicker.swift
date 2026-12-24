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
import InfomaniakDI
import MultiplatformCalendar
import SwiftUI

struct PhoneContactsPicker: View {
    private enum LoadState {
        case loading
        case loaded([ContactSection])
        case failed
    }

    @LazyInjectService private var contactsService: ContactsService
    let attendees: [Attendee]
    @State private var loadState = LoadState.loading

    let onSelect: (UIAttendee) -> Void

    var body: some View {
        Group {
            switch loadState {
            case .loading:
                ProgressView()
            case let .loaded(sections):
                if sections.isEmpty {
                    ContentUnavailableView {
                        Label(CalendarResourcesStrings.attendeesEmptyStateTitle, symbol: .usersStacked)
                    } description: {
                        Text(CalendarResourcesStrings.attendeesEmptyStateDescription)
                    }
                } else {
                    let contactList = PhoneContactList(sections: sections, attendees: attendees, onSelect: onSelect)
                    if #available(iOS 26.0, *) {
                        contactList
                    } else {
                        ScrollViewReader { proxy in
                            contactList
                                .safeAreaInset(edge: .trailing, spacing: 0) {
                                    ContactSectionIndex(sections: sections) { title in
                                        proxy.scrollTo(title, anchor: .top)
                                    }
                                }
                        }
                    }
                }
            case .failed:
                ContentUnavailableView {
                    Label(CalendarResourcesStrings.attendeesEmptyStateTitle, symbol: .usersStacked)
                } description: {
                    Text(CalendarResourcesStrings.attendeesEmptyStateDescription)
                }
            }
        }
        .navigationTitle(CalendarResourcesStrings.onboardingThreeTitle)
        .toolbarTitleDisplayMode(.inline)
        .task { await loadContacts() }
    }

    private func loadContacts() async {
        do {
            let contacts = try await contactsService.fetchContacts()
            guard !Task.isCancelled else { return }
            let sections = groupContactsByInitial(contacts)
            loadState = .loaded(sections)
        } catch {
            guard !Task.isCancelled else { return }
            loadState = .failed
        }
    }
}

private struct PhoneContactList: View {
    let sections: [ContactSection]
    let attendees: [Attendee]
    let onSelect: (UIAttendee) -> Void

    var body: some View {
        let invitedEmails = Set(attendees.map { $0.email.lowercased() })
        let isLimitReached = attendees.count >= EventDraftValidator.maximumAttendeeCount

        List {
            if isLimitReached {
                InformationBlockView(
                    state: .info,
                    text: EventDraftValidator.ValidationError.tooManyAttendees.errorDescription
                )
            }

            ForEach(sections) { section in
                let contactSection = Section(section.title) {
                    ForEach(section.contacts) { contact in
                        ForEach(contact.emailAddresses, id: \.self) { address in
                            let attendee = makeAttendee(from: contact, email: address.lowercased())
                            let isInvited = invitedEmails.contains(attendee.email)
                            EditableAttendeeRow(
                                attendee: attendee,
                                addedState: isInvited ? .sameEmail : .notAdded,
                                showCheckmark: true
                            ) {
                                onSelect(attendee)
                            }
                            .disabled(isInvited || isLimitReached)
                        }
                    }
                }
                if #available(iOS 26.0, *) {
                    contactSection.sectionIndexLabel(section.title)
                } else {
                    contactSection.id(section.id)
                }
            }
        }
    }

    private func makeAttendee(from contact: PhoneContact, email: String) -> UIAttendee {
        let displayName = contact.fullName.isEmpty ? nil : contact.fullName
        let sdkContact = Contact(
            email: email,
            name: displayName ?? email,
            avatar: ContactAvatarDevice(id: contact.id),
            comesFromApi: false
        )
        return UIAttendee(displayName: displayName, email: email, status: .needsAction, contact: UIContact(contact: sdkContact))
    }
}

private struct ContactSectionIndex: View {
    let sections: [ContactSection]
    let onSelect: (String) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(sections) { section in
                    Button(section.title) { onSelect(section.id) }
                }
            }
            .font(.caption2.weight(.semibold))
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollIndicators(.hidden)
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, IKPadding.micro)
    }
}
