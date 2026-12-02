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

import Foundation
import InfomaniakCoreSwiftUI
import MultiplatformCalendar
import UniformTypeIdentifiers

public struct UIEventAttachment: Identifiable, Hashable, Sendable {
    public let id: String
    public let filename: String
    public let mimeType: String?
    public let url: URL?

    public var fileType: FileType {
        let candidates = [
            mimeType.flatMap { UTType(mimeType: $0) },
            UTType(filenameExtension: (filename as NSString).pathExtension)
        ]
        let uti = candidates.compactMap { $0 }.first { $0.isDeclared && $0 != .data }

        return FileTypeProvider(uti: uti).fileType
    }

    public init(id: String, filename: String, mimeType: String? = nil, url: URL? = nil) {
        self.id = id
        self.filename = filename
        self.mimeType = mimeType
        self.url = url
    }
}

public extension UIEventAttachment {
    init(attachment: MultiplatformCalendar.EventAttachment) {
        id = attachment.url
        filename = attachment.filename
        mimeType = attachment.mimetype
        url = URL(string: attachment.url)
    }
}

public extension UIEventAttachment {
    static let previews = [
        UIEventAttachment(
            id: "1",
            filename: "How to not get fired.pdf",
            mimeType: "application/pdf",
            url: URL(string: "https://kdrive.infomaniak.com/app/share/1/00000000-0000-0000-0000-000000000001")
        ),
        UIEventAttachment(id: "2", filename: "Bob.txt"),
        UIEventAttachment(id: "3", filename: "Next loto results.png", mimeType: "image/png"),
        UIEventAttachment(id: "4", filename: "Budget.xlsx", mimeType: "application/octet-stream")
    ]
}
