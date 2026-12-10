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
import CalendarResources
import ESDSFoundation
import SwiftUI

struct EventAlarmRowView: View {
    @Environment(\.esdsTheme) private var theme

    @State private var isShowingAddAlarmView = false

    @Binding var alarm: EventAlarmDraft?

    let action: UIAlarmAction
    let isAllDay: Bool

    private var noneLabel: String {
        action == .display
            ? CalendarResourcesStrings.alarmOffsetNoneNotification
            : CalendarResourcesStrings.alarmOffsetNone
    }

    private var presets: [AlarmPreset] {
        if isAllDay {
            return AllDayAlarmOffset.allCases.map { AlarmPreset(trigger: $0.trigger, label: $0.label) }
        } else {
            return AlarmOffset.allCases.map { AlarmPreset(trigger: $0.trigger, label: $0.label) }
        }
    }

    private var defaultCustomTrigger: UIAlarmTrigger {
        isAllDay ? AllDayAlarmOffset.sameDay.trigger : AlarmOffset.fiveMinutesBefore.trigger
    }

    private var selection: AlarmRowSelection {
        guard let alarm else { return .none }
        return presets.contains { $0.trigger == alarm.trigger } ? .preset(alarm.trigger) : .currentCustom
    }

    private var selectionBinding: Binding<AlarmRowSelection> {
        Binding(
            get: { selection },
            set: { newSelection in
                switch newSelection {
                case .none:
                    alarm = nil
                case .preset(let trigger):
                    if let alarm {
                        self.alarm = EventAlarmDraft(id: alarm.id, action: alarm.action, trigger: trigger)
                    } else {
                        alarm = EventAlarmDraft(action: action, trigger: trigger)
                    }
                case .currentCustom:
                    break
                case .custom:
                    isShowingAddAlarmView = true
                }
            }
        )
    }

    var body: some View {
        if action.isEditable {
            Picker(selection: selectionBinding) {
                Section {
                    Text(noneLabel)
                        .tag(AlarmRowSelection.none)
                    ForEach(presets, id: \.trigger) { preset in
                        Text(preset.label)
                            .tag(AlarmRowSelection.preset(preset.trigger))
                    }
                }
                if selection == .currentCustom, let alarm {
                    Text(alarm.label(isAllDay: isAllDay))
                        .tag(AlarmRowSelection.currentCustom)
                }
                Text(CalendarResourcesStrings.customAlarmLabel)
                    .tag(AlarmRowSelection.custom)
            } label: {
                AlarmActionLabel(action: action)
            }
            .tint(theme.color.contentTertiary)
            .pickerStyle(.menu)
            .sheet(isPresented: $isShowingAddAlarmView) {
                NavigationStack {
                    AddAlarmView(
                        alarm: alarm ?? EventAlarmDraft(action: action, trigger: defaultCustomTrigger),
                        isAllDay: isAllDay
                    ) { updatedAlarm in
                        alarm = updatedAlarm
                    }
                }
            }
        } else if let alarm {
            AlarmRowView(alarmDraft: alarm, isAllDay: isAllDay)
        }
    }
}

private struct AlarmPreset {
    let trigger: UIAlarmTrigger
    let label: String
}

private enum AlarmRowSelection: Hashable {
    case none
    case preset(UIAlarmTrigger)
    case currentCustom
    case custom
}

#Preview {
    @Previewable @State var alarm: EventAlarmDraft? = .preview

    Form {
        Section {
            EventAlarmRowView(alarm: $alarm, action: .display, isAllDay: false)
            EventAlarmRowView(alarm: .constant(nil), action: .email, isAllDay: true)
        }
    }
}
