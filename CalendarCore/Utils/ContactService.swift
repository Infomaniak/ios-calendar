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

import Contacts
import Foundation
import InfomaniakCore

public struct PhoneContact: Identifiable, Sendable {
    public let id: String
    public let fullName: String
    public let emailAddresses: [String]
    public let phoneNumbers: [String]
    public let lastName: String

    init(contact: CNContact) {
        id = contact.identifier
        fullName = CNContactFormatter.string(from: contact, style: .fullName) ?? ""
        lastName = contact.familyName
        phoneNumbers = contact.phoneNumbers.map { $0.value.stringValue }

        var seenEmails = Set<String>()
        emailAddresses = contact.emailAddresses.compactMap { labeledEmail in
            let email = (labeledEmail.value as String).trimmingCharacters(in: .whitespacesAndNewlines)
            guard EmailChecker(email: email).validate(), seenEmails.insert(email.lowercased()).inserted else { return nil }
            return email
        }
    }
}
