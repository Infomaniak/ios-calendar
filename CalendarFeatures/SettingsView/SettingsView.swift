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
import InfomaniakCoreCommonUI
import InfomaniakCoreUIResources
import InfomaniakDI
import InfomaniakPrivacyManagement
import SwiftUI

public struct SettingsView: View {
    private static let userReportURL = URL(string: CalendarResourcesStrings.urlUserReport)!

    @LazyInjectService private var matomo: MatomoUtils

    @Environment(\.calendar) private var calendar

    @AppStorage(UserDefaults.shared.key(.theme), store: .shared)
    private var appTheme = DefaultPreferences.theme
    @AppStorage(UserDefaults.shared.key(.firstWeekday), store: .shared)
    private var firstWeekday = DefaultPreferences.firstWeekday
    @AppStorage(UserDefaults.shared.key(.showWeekNumbers), store: .shared)
    private var showWeekNumbers = DefaultPreferences.showWeekNumbers
    @AppStorage(UserDefaults.shared.key(.defaultEventDuration), store: .shared)
    private var defaultEventDuration = DefaultPreferences.defaultEventDuration
    @AppStorage(UserDefaults.shared.key(.customTimeZoneIdentifier), store: .shared)
    private var customTimeZoneIdentifier: String?

    private var weekdayIndices: [Int] {
        let symbols = calendar.weekdaySymbols
        let firstWeekdayIndex = calendar.firstWeekday - 1
        guard symbols.indices.contains(firstWeekdayIndex) else {
            return Array(symbols.indices)
        }

        return Array(symbols.indices[firstWeekdayIndex...]) + Array(symbols.indices[..<firstWeekdayIndex])
    }

    private var customTimeZone: TimeZone {
        customTimeZoneIdentifier.flatMap(TimeZone.init(identifier:)) ?? .current
    }

    private var useSystemTimeZoneBinding: Binding<Bool> {
        Binding {
            customTimeZoneIdentifier == nil
        } set: { useSystemTimeZone in
            customTimeZoneIdentifier = useSystemTimeZone ? nil : TimeZone.current.identifier
        }
    }

    private var customTimeZoneBinding: Binding<TimeZone> {
        Binding {
            customTimeZone
        } set: { timeZone in
            customTimeZoneIdentifier = timeZone.identifier
        }
    }

    public init() {}

    public var body: some View {
        List {
            Section {
                Picker(selection: $appTheme) {
                    ForEach(Theme.allCases, id: \.self) { theme in
                        Label(theme.title, symbol: theme.icon)
                            .tag(theme)
                    }
                } label: {
                    Label(CoreUILocalizable.themeTitle, symbol: appTheme.icon)
                } currentValueLabel: {
                    Text(appTheme.title)
                }
                .pickerStyle(.navigationLink)

                Picker(selection: $firstWeekday) {
                    ForEach(weekdayIndices, id: \.self) { weekdayIndex in
                        Text(calendar.weekdaySymbols[weekdayIndex].localizedCapitalized)
                            .tag(weekdayIndex + 1)
                    }
                } label: {
                    Label(CalendarResourcesStrings.generalSettingsStartOfWeekLabel, symbol: ESDSSymbols.calendarDots)
                }
                .pickerStyle(.navigationLink)

                Toggle(isOn: $showWeekNumbers) {
                    Label(CalendarResourcesStrings.generalSettingsShowWeekNumbersLabel, symbol: ESDSSymbols.calendarNumberOne)
                }
                .toggleStyle(.switch)
            } header: {
                Text(CalendarResourcesStrings.generalSettingsDisplayLabel)
            }

            Section {
                Picker(selection: $defaultEventDuration) {
                    ForEach(DefaultEventDuration.defaultCases, id: \.self) { duration in
                        Text(
                            Duration.seconds(duration.timeInterval)
                                .formatted(.units(allowed: [.hours, .minutes], width: .condensedAbbreviated))
                        )
                        .tag(duration)
                    }
                } label: {
                    Label(CalendarResourcesStrings.generalSettingsDefaultEventDurationLabel, symbol: ESDSSymbols.clock)
                }
                .pickerStyle(.navigationLink)

                NavigationLink {
                    DefaultAlarmsSettingsView()
                } label: {
                    Label(CalendarResourcesStrings.generalSettingsDefaultRemindersLabel, symbol: ESDSSymbols.bubbleTopRightCircle)
                }

                Toggle(isOn: useSystemTimeZoneBinding) {
                    Label(CalendarResourcesStrings.generalSettingsUseDeviceTimeZoneLabel, symbol: ESDSSymbols.globe)
                }
                .toggleStyle(.switch)

                NavigationLink {
                    TimeZoneListView(timeZone: customTimeZoneBinding, referenceDate: .now)
                } label: {
                    LabeledContent {
                        Text(customTimeZone, format: .timeZone(.displayName))
                    } label: {
                        Text(CalendarResourcesStrings.timeZoneLabel)
                    }
                }
                .disabled(customTimeZoneIdentifier == nil)
            } header: {
                Text(CalendarResourcesStrings.generalSettingsEventLabel)
            }

            Section {
                NavigationLink {
                    NotificationSettingsView()
                } label: {
                    Label(CalendarResourcesStrings.generalSettingsNotificationsLabel, symbol: ESDSSymbols.bell)
                }
            } header: {
                Text(CalendarResourcesStrings.generalSettingsAuthorizationsLabel)
            }

            Section {
                NavigationLink {
                    PrivacyManagementView(
                        urlRepository: URLConstants.githubRepositoryURL,
                        backgroundColor: Color(uiColor: .systemGroupedBackground),
                        groupedStyle: true,
                        illustration: CalendarResourcesAsset.Images.privacy.swiftUIImage,
                        userDefaultStore: .shared,
                        userDefaultKeyMatomo: UserDefaults.shared.key(.matomoAuthorized),
                        userDefaultKeySentry: UserDefaults.shared.key(.sentryAuthorized),
                        matomo: matomo
                    )
                } label: {
                    Label(PrivacyManagementView.title, symbol: ESDSSymbols.boxLid)
                }

                SettingsExternalLink(
                    title: CalendarResourcesStrings.generalSettingsSendFeedbackLabel,
                    symbol: ESDSSymbols.bubbleLeftText,
                    destination: Self.userReportURL
                )

                SettingsExternalLink(
                    title: CalendarResourcesStrings.generalSettingsContactSupportLabel,
                    symbol: ESDSSymbols.headset,
                    destination: URLConstants.helpAndSupportURL
                )
            } header: {
                Text(CalendarResourcesStrings.generalSettingsHelpAndPrivacyLabel)
            }
        }
        .navigationTitle(CalendarResourcesStrings.settingsTitle)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: appTheme) { _, _ in
            CalendarMatomoEvent.settings(.changeTheme).track()
        }
        .onChange(of: firstWeekday) { _, _ in
            CalendarMatomoEvent.settings(.changeFirstDayOfWeek).track()
        }
        .onChange(of: defaultEventDuration) { _, _ in
            CalendarMatomoEvent.settings(.changeDefaultEventDuration).track()
        }
        .onChange(of: customTimeZoneIdentifier) { _, _ in
            CalendarMatomoEvent.settings(.changeTimeZone).track()
        }
    }
}

private struct SettingsExternalLink: View {
    @Environment(\.esdsTheme) private var theme

    let title: String
    let symbol: ESDSSymbols
    let destination: URL

    var body: some View {
        Link(destination: destination) {
            HStack {
                Label {
                    Text(title)
                        .foregroundStyle(theme.color.contentPrimary)
                } icon: {
                    symbol.image
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                ESDSSymbols.squareArrowOutUpRight.image
                    .accessibilityHidden(true)
            }
        }
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
}
