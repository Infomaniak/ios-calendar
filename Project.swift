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
import ProjectDescription
import ProjectDescriptionHelpers

let onboardingView = Feature(
    name: "OnboardingView",
    additionalDependencies: [
        TargetDependency.target(name: "\(Constants.projectName)Resources"),
        TargetDependency.external(name: "ESDSFoundation"),
        TargetDependency.external(name: "InfomaniakCoreCommonUI"),
        TargetDependency.external(name: "InfomaniakCoreSwiftUI"),
        TargetDependency.external(name: "InfomaniakCore"),
        TargetDependency.external(name: "InfomaniakCreateAccount"),
        TargetDependency.external(name: "InfomaniakDeviceCheck"),
        TargetDependency.external(name: "InfomaniakLogin"),
        TargetDependency.external(name: "InfomaniakOnboarding"),
        TargetDependency.external(name: "InterAppLogin")
    ]
)

let preloadingView = Feature(
    name: "PreloadingView",
    additionalDependencies: [
        TargetDependency.external(name: "DesignSystem"),
        TargetDependency.external(name: "InfomaniakCore"),
        TargetDependency.external(name: "InfomaniakCoreCommonUI"),
        TargetDependency.external(name: "InfomaniakCoreSwiftUI"),
        TargetDependency.external(name: "InfomaniakDI")
    ]
)

let eventDetailsView = Feature(
    name: "EventDetailsView",
    additionalDependencies: [
        TargetDependency.target(name: "CalendarEditableAttendees"),
        TargetDependency.target(name: "CalendarEventFormView"),
        TargetDependency.target(name: "\(Constants.projectName)Resources"),
        TargetDependency.external(name: "MultiplatformCalendar"),
        TargetDependency.external(name: "DesignSystem"),
        TargetDependency.external(name: "ESDSCalendar"),
        TargetDependency.external(name: "ESDSSymbols"),
        TargetDependency.external(name: "InfomaniakCoreSwiftUI"),
        TargetDependency.external(name: "InfomaniakDI")
    ]
)

let editableAttendees = Feature(
    name: "EditableAttendees",
    additionalDependencies: [
        TargetDependency.target(name: "CalendarResources"),
        TargetDependency.external(name: "DesignSystem"),
        TargetDependency.external(name: "ESDSSymbols"),
        TargetDependency.external(name: "ESDSFoundation"),
        TargetDependency.external(name: "MultiplatformCalendar"),
        TargetDependency.external(name: "OrderedCollections"),
        TargetDependency.external(name: "InfomaniakCore"),
        TargetDependency.external(name: "InfomaniakDI")
    ]
)

let eventFormView = Feature(
    name: "EventFormView",
    additionalDependencies: [
        editableAttendees,
        TargetDependency.target(name: "CalendarResources"),
        TargetDependency.external(name: "MultiplatformCalendar"),
        TargetDependency.external(name: "DesignSystem"),
        TargetDependency.external(name: "ESDSFoundation"),
        TargetDependency.external(name: "ESDSSymbols"),
        TargetDependency.external(name: "InfomaniakCore"),
        TargetDependency.external(name: "InfomaniakCoreUIResources"),
        TargetDependency.external(name: "InfomaniakDI")
    ]
)

let calendarView = Feature(
    name: "CalendarView",
    additionalDependencies: [
        eventDetailsView,
        eventFormView,
        TargetDependency.target(name: "\(Constants.projectName)Resources"),
        TargetDependency.external(name: "MultiplatformCalendar"),
        TargetDependency.external(name: "AsyncAlgorithms"),
        TargetDependency.external(name: "DesignSystem"),
        TargetDependency.external(name: "ESDSCalendar"),
        TargetDependency.external(name: "ESDSSymbols"),
        TargetDependency.external(name: "Eventually"),
        TargetDependency.external(name: "InfomaniakCoreUIResources"),
        TargetDependency.external(name: "InfomaniakDI")
    ]
)

let settingsView = Feature(
    name: "SettingsView",
    additionalDependencies: [
        onboardingView,
        TargetDependency.target(name: "\(Constants.projectName)Resources"),
        TargetDependency.external(name: "MultiplatformCalendar"),
        TargetDependency.external(name: "DesignSystem"),
        TargetDependency.external(name: "ESDSFoundation"),
        TargetDependency.external(name: "ESDSSymbols"),
        TargetDependency.external(name: "InfomaniakCore"),
        TargetDependency.external(name: "InfomaniakCoreCommonUI"),
        TargetDependency.external(name: "InfomaniakCoreUIResources"),
        TargetDependency.external(name: "InfomaniakDI"),
        TargetDependency.external(name: "InfomaniakLogin"),
        TargetDependency.external(name: "InfomaniakPrivacyManagement"),
        TargetDependency.external(name: "MultiplatformCalendar")
    ]
)

let calendarListView = Feature(
    name: "CalendarListView",
    additionalDependencies: [
        settingsView,
        TargetDependency.target(name: "CalendarResources"),
        TargetDependency.external(name: "MultiplatformCalendar"),
        TargetDependency.external(name: "ESDSFoundation"),
        TargetDependency.external(name: "ESDSSymbols"),
        TargetDependency.external(name: "InfomaniakCoreSwiftUI"),
        TargetDependency.external(name: "InfomaniakDI")
    ]
)

let mainView = Feature(
    name: "MainView",
    additionalDependencies: [
        calendarView,
        eventFormView,
        eventDetailsView,
        calendarListView,
        settingsView,
        TargetDependency.target(name: "CalendarResources"),
        TargetDependency.external(name: "DesignSystem"),
        TargetDependency.external(name: "MultiplatformCalendar"),
        TargetDependency.external(name: "ESDSSymbols"),
        TargetDependency.external(name: "InAppTwoFactorAuthentication"),
        TargetDependency.external(name: "InfomaniakDI"),
        TargetDependency.external(name: "InfomaniakCore")
    ]
)

let rootView = Feature(
    name: "RootView",
    additionalDependencies: [
        onboardingView,
        preloadingView,
        mainView,
        TargetDependency.external(name: "InfomaniakDI")
    ]
)

let mainiOSAppFeatures = [
    onboardingView,
    preloadingView,
    calendarView,
    editableAttendees,
    eventFormView,
    eventDetailsView,
    calendarListView,
    settingsView,
    mainView,
    rootView
]

let project = Project(
    name: Constants.projectName,
    options: .options(developmentRegion: "en"),
    targets: mainiOSAppFeatures.asTargets + [
        .target(
            name: Constants.projectName,
            destinations: .iOS,
            product: .app,
            bundleId: Constants.baseIdentifier,
            deploymentTargets: Constants.deploymentTarget,
            infoPlist: "\(Constants.projectName)/Resources/Info.plist",
            resources: [
                "\(Constants.projectName)/Resources/LaunchScreen.storyboard",
                "\(Constants.projectName)/Resources/Assets.xcassets",
                "\(Constants.projectName)/Resources/PrivacyInfo.xcprivacy",
                "\(Constants.projectName)/Resources/Localizable/**/InfoPlist.strings",
                "\(Constants.projectName)/Resources/Localizable/**/Localizable.strings",
                "\(Constants.projectName)/Resources/AppIcon.icon/**"
            ],
            buildableFolders: [
                .folder("\(Constants.projectName)/Sources")
            ],
            entitlements: "\(Constants.projectName)/Resources/\(Constants.projectName).entitlements",
            scripts: [
                Constants.swiftlintScript,
                Constants.stripSymbolsScript
            ],
            dependencies: [
                .target(name: "\(Constants.projectName)Core"),
                .target(name: "\(Constants.projectName)CoreUI"),
                .target(name: "\(Constants.projectName)Resources"),
                rootView.asDependency,
                .target(name: "\(Constants.projectName)Widget"),
                .external(name: "ESDSCalendar"),
                .external(name: "InAppTwoFactorAuthentication"),
                .external(name: "InfomaniakCore"),
                .external(name: "InfomaniakCoreSwiftUI"),
                .external(name: "InfomaniakCreateAccount"),
                .external(name: "InfomaniakDI"),
                .external(name: "InfomaniakLogin"),
                .external(name: "InfomaniakNotifications"),
                .external(name: "InterAppLogin")
            ],
            settings: .settings(base: Constants.baseSettings),
            environmentVariables: [
                "hostname": .environmentVariable(value: "\(ProcessInfo.processInfo.hostName).", isEnabled: true)
            ].merging(ProxymanCertificate.environmentVariables) { current, _ in current }
        ),
        .target(
            name: "\(Constants.projectName)Widget",
            destinations: .iOS,
            product: .appExtension,
            bundleId: "\(Constants.baseIdentifier).WidgetExtension",
            deploymentTargets: Constants.deploymentTarget,
            infoPlist: .extendingDefault(with: [
                "AppIdentifierPrefix": "$(AppIdentifierPrefix)",
                "CFBundleDisplayName": "Infomaniak Calendar",
                "CFBundleShortVersionString": "$(MARKETING_VERSION)",
                "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)",
                // This key is needed while we don't have localizations in the target (Xcode infers from .strings files)
                "CFBundleLocalizations": ["da", "de", "el", "en", "es", "fi", "fr", "it", "nb", "nl", "pl", "pt", "sv"],
                "NSExtension": [
                    "NSExtensionPointIdentifier": "com.apple.widgetkit-extension"
                ]
            ]),
            buildableFolders: [
                .folder("\(Constants.projectName)Widget/Sources")
            ],
            entitlements: "\(Constants.projectName)Widget/Resources/\(Constants.projectName)Widget.entitlements",
            dependencies: [
                .target(name: "\(Constants.projectName)Core"),
                .target(name: "\(Constants.projectName)CoreUI"),
                .target(name: "\(Constants.projectName)Resources"),
                .external(name: "DesignSystem"),
                .external(name: "ESDSCalendar"),
                .external(name: "ESDSFoundation"),
                .external(name: "ESDSSymbols"),
                .external(name: "InfomaniakDI"),
                .external(name: "MultiplatformCalendar")
            ],
            settings: .settings(base: Constants.baseSettings)
        ),
        .target(name: "\(Constants.projectName)Core",
                destinations: Constants.destinations,
                product: Constants.productTypeBasedOnEnv,
                bundleId: "\(Constants.baseIdentifier).core",
                deploymentTargets: Constants.deploymentTarget,
                infoPlist: .default,
                buildableFolders: [
                    .folder("\(Constants.projectName)Core/")
                ],
                dependencies: [
                    .target(name: "\(Constants.projectName)Resources"),
                    .external(name: "AsyncAlgorithms"),
                    .external(name: "ESDSSymbols"),
                    .external(name: "DeviceAssociation"),
                    .external(name: "InAppTwoFactorAuthentication"),
                    .external(name: "InfomaniakCore"),
                    .external(name: "InfomaniakCoreCommonUI"),
                    .external(name: "InfomaniakDI"),
                    .external(name: "InfomaniakDeviceCheck"),
                    .external(name: "InfomaniakLogin"),
                    .external(name: "InfomaniakNotifications"),
                    .external(name: "InterAppLogin"),
                    .external(name: "MultiplatformCalendar")
                ],
                settings: .settings(base: Constants.baseSettings)),
        .target(name: "\(Constants.projectName)CoreUI",
                destinations: Constants.destinations,
                product: Constants.productTypeBasedOnEnv,
                bundleId: "\(Constants.baseIdentifier).coreui",
                deploymentTargets: Constants.deploymentTarget,
                infoPlist: .default,
                buildableFolders: [
                    .folder("\(Constants.projectName)CoreUI/")
                ],
                dependencies: [
                    .target(name: "\(Constants.projectName)Core"),
                    .target(name: "\(Constants.projectName)Resources"),
                    .external(name: "MultiplatformCalendar"),
                    .external(name: "ESDSFoundation"),
                    .external(name: "ESDSSymbols"),
                    .external(name: "InfomaniakCore"),
                    .external(name: "InfomaniakCoreSwiftUI"),
                    .external(name: "InfomaniakDI"),
                    .external(name: "NukeUI")
                ],
                settings: .settings(base: Constants.baseSettings)),
        .target(name: "\(Constants.projectName)Resources",
                destinations: Constants.destinations,
                product: Constants.productTypeBasedOnEnv,
                bundleId: "\(Constants.baseIdentifier).resources",
                deploymentTargets: Constants.deploymentTarget,
                infoPlist: .default,
                resources: [
                    "\(Constants.projectName)Resources/**/*.xcassets",
                    "\(Constants.projectName)Resources/**/*.strings",
                    "\(Constants.projectName)Resources/**/*.stringsdict",
                    "\(Constants.projectName)Resources/**/*.json"
                ],
                settings: .settings(base: Constants.baseSettings)),
        .target(
            name: "\(Constants.projectName)Tests",
            destinations: .iOS,
            product: .unitTests,
            bundleId: "\(Constants.baseIdentifier).tests",
            infoPlist: .default,
            buildableFolders: [
                .folder("\(Constants.projectName)Tests")
            ],
            dependencies: [
                .target(name: Constants.projectName),
                .target(name: "\(Constants.projectName)Core"),
                .target(name: "\(Constants.projectName)CoreUI"),
                .target(name: "\(Constants.projectName)Resources"),
                calendarView.asDependency,
                eventFormView.asDependency,
                .external(name: "InfomaniakCore"),
                .external(name: "InfomaniakLogin"),
                .external(name: "MultiplatformCalendar")
            ]
        ),
        .target(
            name: "\(Constants.projectName)UITests",
            destinations: .iOS,
            product: .uiTests,
            bundleId: "\(Constants.baseIdentifier).uitests",
            infoPlist: .default,
            buildableFolders: [
                .folder("\(Constants.projectName)UITests")
            ],
            dependencies: [.target(name: Constants.projectName)]
        )
    ],
    fileHeaderTemplate: .file("file-header-template.txt")
)
