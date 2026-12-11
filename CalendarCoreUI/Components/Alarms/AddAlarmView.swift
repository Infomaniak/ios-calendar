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
import SwiftUI

struct AddAlarmView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var amount: Int
    @State private var period: Duration.UnitsFormatStyle.Unit
    @State private var timeOfDay: Date
    @State private var action: UIAlarmAction

    let alarm: EventAlarmDraft
    let isAllDay: Bool
    let onAdd: (EventAlarmDraft) -> Void

    private var periods: [Duration.UnitsFormatStyle.Unit] {
        isAllDay ? [.days] : [.minutes, .hours, .days]
    }

    private var allDayTime: AllDayAlarmTime {
        let components = Calendar.current.dateComponents([.hour, .minute], from: timeOfDay)
        let secondsFromMidnight = TimeInterval((components.hour ?? 0) * 3600 + (components.minute ?? 0) * 60)
        return AllDayAlarmTime(daysBefore: amount, secondsFromMidnight: secondsFromMidnight)
    }

    init(alarm: EventAlarmDraft, isAllDay: Bool, onAdd: @escaping (EventAlarmDraft) -> Void) {
        if isAllDay {
            let time = Self.allDayConfiguration(for: alarm.trigger)
            _amount = State(wrappedValue: time.daysBefore)
            _period = State(wrappedValue: .days)
            _timeOfDay = State(wrappedValue: time.timeOfDay)
        } else {
            let configuration = Self.configuration(for: alarm.trigger)
            _amount = State(wrappedValue: configuration.amount)
            _period = State(wrappedValue: configuration.period)
            _timeOfDay = State(wrappedValue: .now)
        }
        _action = State(initialValue: alarm.action)
        self.alarm = alarm
        self.isAllDay = isAllDay
        self.onAdd = onAdd
    }

    var body: some View {
        Form {
            Section {
                LabeledContent(CalendarResourcesStrings.reminderTitle) {
                    if isAllDay {
                        Text(allDayTime.label)
                    } else {
                        Text(durationFor(amount: amount), format: .units(allowed: [period], width: .wide))
                    }
                }

                HStack {
                    Picker(CalendarResourcesStrings.otherReminderNumberLabel, selection: $amount) {
                        ForEach(period.amountRange(isAllDay: isAllDay), id: \.self) { value in
                            Text(value, format: .number)
                                .tag(value)
                        }
                    }
                    .pickerStyle(.wheel)

                    Picker(CalendarResourcesStrings.otherReminderPeriodLabel, selection: $period) {
                        ForEach(periods, id: \.self) { option in
                            Text(unitLabelFor(amount: amount, period: option))
                                .tag(option)
                        }
                    }
                    .pickerStyle(.wheel)
                    .onChange(of: period) { _, newPeriod in
                        amount = min(amount, newPeriod.amountRange(isAllDay: isAllDay).upperBound)
                    }
                }

                if isAllDay {
                    DatePicker(
                        CalendarResourcesStrings.selectTimeLabel,
                        selection: $timeOfDay,
                        displayedComponents: .hourAndMinute
                    )
                    // The time of day is converted with the device calendar, which may differ from the app time zone.
                    .environment(\.timeZone, Calendar.current.timeZone)
                }
            }

            Section {
                Picker(CalendarResourcesStrings.otherReminderAlarmKindLabel, selection: $action) {
                    Text(CalendarResourcesStrings.notificationTypeEmail)
                        .tag(UIAlarmAction.email)
                    Text(CalendarResourcesStrings.notificationTypePush)
                        .tag(UIAlarmAction.display)
                }
                .pickerStyle(.menu)
            }
        }
        .navigationTitle(CalendarResourcesStrings.reminderTitle)
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            CloseToolbarItem(action: dismiss.callAsFunction)

            ToolbarItem(placement: .confirmationAction) {
                ConfirmationButton(action: onConfirm)
            }
        }
    }

    private func onConfirm() {
        let trigger: UIAlarmTrigger
        if isAllDay {
            trigger = .allDay(daysBefore: allDayTime.daysBefore, secondsFromMidnight: allDayTime.secondsFromMidnight)
        } else {
            trigger = .relative(offset: -Double(amount) * period.seconds, relatedTo: .start)
        }

        let newAlarm = EventAlarmDraft(id: alarm.id, action: action, trigger: trigger)
        onAdd(newAlarm)
        dismiss()
    }

    private func durationFor(amount: Int) -> Duration {
        Duration.seconds(Double(amount) * period.seconds)
    }

    private func unitLabelFor(amount: Int, period: Duration.UnitsFormatStyle.Unit) -> String {
        switch period {
        case .minutes:
            return CalendarResourcesStrings.unitMinutes(amount)
        case .hours:
            return CalendarResourcesStrings.unitHours(amount)
        case .days:
            return CalendarResourcesStrings.unitDays(amount)
        default:
            preconditionFailure("Unsupported alarm duration unit")
        }
    }

    private static func allDayConfiguration(for trigger: UIAlarmTrigger) -> (daysBefore: Int, timeOfDay: Date) {
        let defaultTime = AllDayAlarmOffset.sameDay.trigger.allDayTime
        guard let time = trigger.allDayTime ?? defaultTime else {
            return (0, .now)
        }

        let daysRange = Duration.UnitsFormatStyle.Unit.days.amountRange(isAllDay: true)
        return (min(time.daysBefore, daysRange.upperBound), time.timeOfDay)
    }

    private static func configuration(for trigger: UIAlarmTrigger) -> (amount: Int, period: Duration.UnitsFormatStyle.Unit) {
        guard case .relative(let offset, .start) = trigger, offset < 0, offset.isFinite else {
            return (5, .minutes)
        }

        let seconds = abs(offset)
        for period in [Duration.UnitsFormatStyle.Unit.days, .hours, .minutes] {
            let count = seconds / period.seconds
            let amountRange = period.amountRange(isAllDay: false)
            if count.rounded() == count,
               count >= Double(amountRange.lowerBound),
               count <= Double(amountRange.upperBound) {
                return (Int(count), period)
            }
        }

        return (5, .minutes)
    }
}

private extension Duration.UnitsFormatStyle.Unit {
    var seconds: TimeInterval {
        switch self {
        case .minutes:
            return 60
        case .hours:
            return 3600
        case .days:
            return 86400
        default:
            preconditionFailure("Unsupported alarm duration unit")
        }
    }

    func amountRange(isAllDay: Bool) -> ClosedRange<Int> {
        switch self {
        case .minutes:
            return 1 ... 60
        case .hours:
            return 1 ... 24
        case .days:
            return isAllDay ? 0 ... 999 : 1 ... 999
        default:
            preconditionFailure("Unsupported alarm duration unit")
        }
    }
}

#Preview {
    NavigationStack {
        AddAlarmView(alarm: .preview, isAllDay: false) { _ in }
    }
}

#Preview("All day") {
    NavigationStack {
        AddAlarmView(alarm: EventAlarmDraft(action: .email, trigger: AllDayAlarmOffset.oneDayBefore.trigger),
                     isAllDay: true) { _ in
        }
    }
}
