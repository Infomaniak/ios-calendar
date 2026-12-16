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

import DesignSystem
import ESDSCalendar
import ESDSFoundation
import SwiftUI

struct MonthPickerView: View {
    @Environment(\.calendar) private var calendar

    @State private var months: CalendarPeriodCollection?
    @State private var scrollPosition = ScrollPosition(idType: Int.self)

    @Binding var selectedDate: Date

    var showsDivider = true

    var body: some View {
        VStack(spacing: IKPadding.small) {
            if showsDivider {
                Divider()
                    .padding(.horizontal, value: .small)
            }

            if let months {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 0) {
                        ForEach(months) { month in
                            MonthPickerCell(
                                month: month,
                                selectedDate: $selectedDate
                            )
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollIndicators(.hidden)
                .scrollPosition($scrollPosition, anchor: .center)
                .onScrollPhaseChange { previousPhase, phase in
                    guard previousPhase.isScrolling, phase == .idle else { return }
                    recenterMonthsIfNeeded()
                }
                .fixedSize(horizontal: false, vertical: true)
                .id(months.origin)
            }
        }
        .padding(.vertical, value: .mini)
        .onChange(of: calendar, initial: true) { _, _ in
            resetMonths(around: calendar.monthStart(for: selectedDate))
        }
        .onChange(of: calendar.monthStart(for: selectedDate)) { _, newValue in
            if let index = months?.index(for: newValue) {
                withAnimation {
                    scrollPosition.scrollTo(id: index)
                }
            } else {
                resetMonths(around: newValue)
            }
        }
    }

    private func resetMonths(around month: Date) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            months = CalendarPeriodCollection(
                calendar: calendar,
                component: .month,
                origin: month,
                indices: CalendarPeriodOffsets.pickerMonths
            )
            scrollPosition.scrollTo(id: 0)
        }
    }

    private func recenterMonthsIfNeeded() {
        guard let months,
              let index = scrollPosition.viewID(type: Int.self),
              months.isNearEdge(index, margin: CalendarPeriodOffsets.pickerRecenterMargin) else { return }

        resetMonths(around: months[index].date)
    }
}

private struct MonthPickerCell: View {
    @Environment(\.calendar) private var calendar

    let month: CalendarPeriodCollection.Period

    @Binding var selectedDate: Date

    var body: some View {
        let date = month.date

        HStack(spacing: IKPadding.micro) {
            if calendar.component(.month, from: date) == 1 {
                Text(date, format: .dateTime.year())
                    .font(.subheadline.weight(.emphasized))
                    .padding(.horizontal, IKPadding.small)
                    .padding(.vertical, IKPadding.micro)
            }

            MonthButton(date: date, selectedDate: $selectedDate)
        }
        .padding(.horizontal, IKPadding.micro)
    }
}

private struct MonthButton: View {
    @Environment(\.calendar) private var calendar

    let date: Date

    @Binding var selectedDate: Date

    private var isCurrentMonth: Bool {
        return calendar.isDate(date, equalTo: .now, toGranularity: .month)
    }

    private var isSelected: Bool {
        return calendar.isDate(date, equalTo: selectedDate, toGranularity: .month)
    }

    var body: some View {
        Button {
            selectedDate = date
        } label: {
            Text(date, format: .dateTime.month(.abbreviated))
                .padding(.horizontal, IKPadding.small)
                .padding(.vertical, IKPadding.micro)
                .daySelectionStyle(isToday: isCurrentMonth, isSelected: isSelected, in: Capsule())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .geometryGroup()
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    @Previewable @State var selectedDate = Date()
    MonthPickerView(selectedDate: $selectedDate)
        .esdsTheme(.calendar)
}

#Preview("Other month selected") {
    @Previewable @State var selectedDate = Calendar.current.date(byAdding: .month, value: -1, to: Date()) ?? Date()
    MonthPickerView(selectedDate: $selectedDate)
        .esdsTheme(.calendar)
}
