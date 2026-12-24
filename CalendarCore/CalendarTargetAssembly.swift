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

import DeviceAssociation
import Foundation
import InAppTwoFactorAuthentication
@preconcurrency import InfomaniakCore
import InfomaniakCoreCommonUI
import InfomaniakDeviceCheck
import InfomaniakDI
import InfomaniakLogin
import InfomaniakNotifications
import InterAppLogin
import MultiplatformCalendar
import OSLog

extension InfomaniakCore.ApiEnvironment {
    var kmpEnvironment: MultiplatformCalendar.AppEnvironment {
        switch self {
        case .prod:
            return .Prod()
        case .preprod:
            return .Preprod()
        case .customHost(let string):
            Logger.general
                .warning(
                    "Using same custom host for both iOS and KMP, but KMP does not support custom ports, so port will be ignored if specified in the string"
                )
            return .Custom(domain: string)
        }
    }
}

open class CalendarTargetAssembly: TargetAssembly {
    private static let apiEnvironment: ApiEnvironment = .prod
    private static let dbRootPath = "calendar"
    private static let appGroupIdentifier = "group.\(bundleId)"
    private static let sharedAppGroupName = "group.com.infomaniak"
    private static let appIdentifierPrefix = Bundle.main.infoDictionary!["AppIdentifierPrefix"] as! String
    private static let keychainGroupIdentifier = "\(appIdentifierPrefix)\(bundleId)"
    private static let matomoSiteId = "-1"

    public static let bundleId = "com.infomaniak.calendar"
    public static let loginConfig = InfomaniakLogin.Config(
        clientId: "019ED5E7-47D9-7C02-A0C0-F5EF862DB5A1",
        loginURL: URL(string: "https://login.\(apiEnvironment.host)/")!,
        accessType: nil
    )

    override public init() {
        super.init()
        ApiEnvironment.current = Self.apiEnvironment
    }

    override open class func getCommonServices() -> [Factory] {
        return [
            Factory(type: CalendarCoreGraph.self) { _, resolver in
                let appGroupPath = try resolver.resolve(
                    type: AppGroupPathProvidable.self,
                    forCustomTypeIdentifier: nil,
                    factoryParameters: nil,
                    resolver: resolver
                )

                return CalendarSDKProvider().sdk(
                    calendar: CalendarSettings(
                        databasePath: appGroupPath.realmRootURL.appending(path: "calendars.db").path(),
                        appEnvironment: ApiEnvironment.current.kmpEnvironment,
                        networkSettings: .init(userAgent: UserAgentBuilder().userAgent),
                        caldavSettings: .init(debugInterception: debugInterception(false))
                    ),
                    crashReport: CrashReportService.shared,
                    contacts: ContactsSettings(
                        databasePath: appGroupPath.realmRootURL.appending(path: "contacts.db").path()
                    )
                )
            },
            Factory(type: AccountManager.self) { _, _ in
                AccountManager()
            },
            Factory(type: CalendarSyncHelper.self) { _, _ in
                CalendarSyncHelper()
            },
            Factory(type: InfomaniakNetworkLoginable.self) { _, _ in
                InfomaniakNetworkLogin(config: loginConfig)
            },
            Factory(type: InfomaniakLoginable.self) { _, _ in
                InfomaniakLogin(config: loginConfig)
            },
            Factory(type: KeychainHelper.self) { _, _ in
                KeychainHelper(accessGroup: Self.keychainGroupIdentifier)
            },
            Factory(type: TokenStore.self) { _, _ in
                TokenStore()
            },
            Factory(type: DavCredentialsKeychainHelper.self) { _, _ in
                DavCredentialsKeychainHelper(accessGroup: Self.keychainGroupIdentifier)
            },
            Factory(type: DeviceManagerable.self) { _, _ in
                let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
                return DeviceManager(
                    appGroupIdentifier: Self.sharedAppGroupName,
                    appMarketingVersion: version,
                    capabilities: [.twoFactorAuthenticationChallengeApproval]
                )
            },
            Factory(type: InAppTwoFactorAuthenticationManagerable.self) { _, _ in
                InAppTwoFactorAuthenticationManager()
            },
            Factory(type: InfomaniakNotifications.self) { _, _ in
                InfomaniakNotifications(appGroup: appGroupIdentifier)
            },
            Factory(type: AppGroupPathProvidable.self) { _, _ in
                guard let provider = AppGroupPathProvider(
                    realmRootPath: dbRootPath,
                    appGroupIdentifier: appGroupIdentifier
                ) else {
                    fatalError("could not safely init AppGroupPathProvider")
                }

                return provider
            },
            Factory(type: ConnectedAccountManagerable.self) { _, _ in
                ConnectedAccountManager(currentAppKeychainIdentifier: Self.bundleId)
            },
            Factory(type: OrientationManageable.self) { _, _ in
                OrientationManager()
            },
            Factory(type: EventAlarmNotificationsService.self) { _, _ in
                EventAlarmNotificationsService()
            },
            Factory(type: MatomoUtils.self) { _, _ in
                let matomo = MatomoUtils(siteId: matomoSiteId, baseURL: URLConstants.matomoURL)
                #if DEBUG
                matomo.optOut(true)
                #endif
                return matomo
            }
        ]
    }

    override open class func getTargetServices() -> [Factory] {
        return [
            Factory(type: AppLaunchCounter.self) { _, _ in
                AppLaunchCounter()
            },
            Factory(type: ContactsService.self) { _, _ in
                ContactsService()
            }
        ]
    }

    private static func debugInterception(_ isEnabled: Bool) -> CaldavDebugInterceptionSettings? {
        #if DEBUG
        guard isEnabled else { return nil }

        guard let base64Certificate = ProcessInfo.processInfo.environment["PROXYMAN_CA_PEM_BASE64"],
              let certificateData = Data(base64Encoded: base64Certificate),
              let certificate = String(data: certificateData, encoding: .utf8) else {
            return nil
        }

        return CaldavDebugInterceptionSettings(extraRootCertificatesPem: [certificate])
        #else
        return nil
        #endif
    }
}
