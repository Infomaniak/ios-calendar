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
import DesignSystem
import SwiftUI

struct AttachmentRow: View {
    let attachment: UIEventAttachment

    var body: some View {
        if let url = attachment.url {
            Link(destination: url) {
                AttachmentLabel(attachment: attachment)
            }
        } else {
            AttachmentLabel(attachment: attachment)
        }
    }
}

private struct AttachmentLabel: View {
    let attachment: UIEventAttachment

    var body: some View {
        Label {
            Text(attachment.filename)
                .lineLimit(1)
                .truncationMode(.middle)
        } icon: {
            attachment.fileType.image
                .resizable()
                .frame(width: 20, height: 20)
                .foregroundStyle(attachment.fileType.color)
        }
        .labelStyle(.formLabel)
    }
}

#Preview {
    Form {
        Section {
            ForEach(UIEventAttachment.previews) { attachment in
                AttachmentRow(attachment: attachment)
            }
        }
    }
}
