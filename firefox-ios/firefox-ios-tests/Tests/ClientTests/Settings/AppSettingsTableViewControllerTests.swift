// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Shared
import SwiftUI
import UIKit
import XCTest
import Common
@testable import Client

@MainActor
class AppSettingsTableViewControllerTests: XCTestCase {
    private var profile: Profile!
    private var tabManager: MockTabManager!
    private var appAuthenticator: MockAppAuthenticator!
    private var delegate: MockSettingsFlowDelegate!
    private var applicationHelper: MockApplicationHelper!
    private var mockSettingsDelegate: MockSettingsDelegate!
    private var mockParentCoordinator: MockSettingsFlowDelegate!
    private var mockGleanUsageReportingMetricsService: MockGleanUsageReportingMetricsService!

    override func setUp() async throws {
        try await super.setUp()
        DependencyHelperMock().bootstrapDependencies()
        self.profile = makeProfile()
        self.tabManager = MockTabManager()
        self.appAuthenticator = MockAppAuthenticator()
        self.delegate = MockSettingsFlowDelegate()
        self.applicationHelper = MockApplicationHelper()
        self.mockSettingsDelegate = MockSettingsDelegate()
        self.mockParentCoordinator = MockSettingsFlowDelegate()
        self.mockGleanUsageReportingMetricsService = MockGleanUsageReportingMetricsService(profile: makeProfile())
    }

    override func tearDown() async throws {
        DependencyHelperMock().reset()
        self.profile = nil
        self.tabManager = nil
        self.appAuthenticator = nil
        self.delegate = nil
        self.applicationHelper = nil
        try await super.tearDown()
    }

    func testRouteNotHandled_delegatesArentCalled() {
        let subject = createSubject()
        subject.handle(route: .clearPrivateData)

        XCTAssertEqual(delegate.showCreditCardSettingsCalled, 0)
        XCTAssertEqual(delegate.showDevicePassCodeCalled, 0)
    }

    func testCreditCard_whenDeviceOwnerAuthenticated_showCreditCardSettings() {
        appAuthenticator.authenticationState = .deviceOwnerAuthenticated
        let subject = createSubject()
        subject.parentCoordinator = delegate

        subject.handle(route: .creditCard)

        XCTAssertEqual(delegate.showCreditCardSettingsCalled, 1)
    }

    func testCreditCard_whenPassCodeRequired_showDevicePasscode() {
        appAuthenticator.authenticationState = .passCodeRequired
        let subject = createSubject()
        subject.parentCoordinator = delegate

        subject.handle(route: .creditCard)

        XCTAssertEqual(delegate.showDevicePassCodeCalled, 1)
    }

    func testCreditCard_whenDeviceOwnerFailed_showNothing() {
        appAuthenticator.authenticationState = .deviceOwnerFailed
        let subject = createSubject()
        subject.parentCoordinator = delegate

        subject.handle(route: .creditCard)

        XCTAssertEqual(delegate.showDevicePassCodeCalled, 0)
        XCTAssertEqual(delegate.showCreditCardSettingsCalled, 0)
    }

    func testPassword_whenNeedShowingLoginOnboarding_showOnboarding() {
        UserDefaults.standard.set(false, forKey: LoginOnboarding.HasSeenLoginOnboardingKey)
        let subject = createSubject()
        subject.parentCoordinator = delegate

        subject.handle(route: .password)

        XCTAssertEqual(delegate.showPasswordManagerCalled, 1)
        XCTAssertTrue(delegate.savedShouldShowOnboarding)
    }

    func testPassword_whenHasAlreadyShownLoginOnboarding_authenticateAndShowPassword() {
        appAuthenticator.authenticationState = .deviceOwnerAuthenticated
        UserDefaults.standard.set(true, forKey: LoginOnboarding.HasSeenLoginOnboardingKey)
        let subject = createSubject()
        subject.parentCoordinator = delegate

        subject.handle(route: .password)

        XCTAssertEqual(delegate.showPasswordManagerCalled, 1)
        XCTAssertFalse(delegate.savedShouldShowOnboarding)
    }

    func testPressedShowTour_openOnboardingDeeplinkURL() {
        let subject = createSubject()
        subject.parentCoordinator = delegate

        subject.pressedShowTour()

        XCTAssertEqual(delegate.didFinishShowingSettingsCalled, 1)
        XCTAssertEqual(applicationHelper.lastOpenURL,
                       URL(string: URL.mozInternalScheme + "://deep-link?url=/action/show-intro-onboarding")!)
    }

    func testShowExperiments_openExperiments() {
        let subject = createSubject()
        subject.parentCoordinator = delegate

        subject.pressedExperiments()

        XCTAssertEqual(delegate.showExperimentsCalled, 1)
    }

    func testDelegatesAreSet() {
        let subject = createSubject()

        // NOTE: The subject holds a weak reference to these delegates, so we have to store them for the length of the test
        // duration, or else they will deallocate before the following assertion checks.
        XCTAssertNotNil(subject.settingsDelegate)
        XCTAssertNotNil(subject.parentCoordinator)
    }

    func testPersonalVersionTapsDoNotExposeDebugSettings() throws {
        try XCTSkipUnless(AppInfo.isPersonalBuild)
        let subject = createSubject()
        let settings = subject.generateSettings().flatMap { $0.children }
        let version = try XCTUnwrap(settings.first { $0 is VersionSetting })
        for _ in 0..<5 { version.onClick(nil) }

        let sections = subject.generateSettings()
        XCTAssertFalse(sections.contains { $0.title?.string == "Debug" })
        XCTAssertFalse(sections.flatMap { $0.children }.contains { $0 is HiddenSetting })
    }

    func testPersonalSettingsSeparateCertificateControlsFromAbout() throws {
        try XCTSkipUnless(AppInfo.isPersonalBuild)
        let subject = createSubject()
        let sections = subject.generateSettings()
        let privacy = try XCTUnwrap(sections.first { $0.title?.string == .AppSettingsPrivacyTitle })
        XCTAssertEqual(privacy.children.filter { $0 is MinistryCertificateSetting }.count, 1)
        let group = try XCTUnwrap(sections.first { $0.title?.string == .CertBrowserAbout })
        XCTAssertFalse(group.children.contains { $0 is MinistryCertificateSetting || $0 is BoolSetting })
        XCTAssertTrue(group.children.contains { $0 is ShowIntroductionSetting })
        let version = try XCTUnwrap(group.children.compactMap { $0 as? VersionSetting }.first)
        let display = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        XCTAssertEqual(AppInfo.displayVersion, display)
        XCTAssertEqual(AppInfo.appVersion, Bundle.main.object(forInfoDictionaryKey: "FirefoxBaseVersion") as? String)
        XCTAssertTrue(version.status?.string.contains("Firefox \(AppInfo.appVersion)") == true)
        XCTAssertTrue(group.children.contains { $0 is CertBrowserPrivacySetting })
        let notices = sections.flatMap { $0.children }.filter {
            $0.accessibilityIdentifier == AccessibilityIdentifiers.Settings.PrivacyPolicy.title
        }
        XCTAssertEqual(notices.count, 1)
    }

    func testCertificateSettingsShowPendingChangeUntilRevertedOrRestarted() throws {
        let subject = createSubject()
        let key = MinistryCertificateTrust.preferenceKey
        let screen = MinistryCertificateSettings(windowUUID: subject.windowUUID, prefs: profile.prefs, active: true)
        profile.prefs.setBool(true, forKey: key)
        let sections = screen.generateSettings()
        let toggle = try XCTUnwrap(sections.first?.children.first as? BoolSetting)
        XCTAssertEqual(toggle.prefKey, key)
        XCTAssertEqual(toggle.getDefaultValue(), true)
        XCTAssertEqual(sections.first?.footerTitle?.string, .Settings.Browsing.TrustMinistryCertificatesDescription)
        let root = try XCTUnwrap(sections.last?.children.first)
        XCTAssertEqual(root.title?.string, "Russian Trusted Root CA")
        XCTAssertFalse(root.enabled)
        XCTAssertEqual(root.accessoryType, .none)
        profile.prefs.setBool(false, forKey: key)
        XCTAssertEqual(screen.generateSettings().first?.footerTitle?.string, .CertBrowserRestart)
        let afterRestart = MinistryCertificateSettings(
            windowUUID: subject.windowUUID,
            prefs: profile.prefs,
            active: false
        )
        XCTAssertNotEqual(afterRestart.generateSettings().first?.footerTitle?.string, .CertBrowserRestart)
        profile.prefs.setBool(true, forKey: key)
        XCTAssertNotEqual(screen.generateSettings().first?.footerTitle?.string, .CertBrowserRestart)
    }

    func testPersonalSettingsShowLocalNoticeAndKeepLicenses() throws {
        try XCTSkipUnless(AppInfo.isPersonalBuild)
        let subject = createSubject()
        let settings = subject.generateSettings().flatMap { $0.children }
        XCTAssertFalse(settings.contains { $0 is PrivacyPolicySetting })
        let notice = try XCTUnwrap(settings.first { $0 is CertBrowserPrivacySetting })
        XCTAssertNil(notice.url)
        XCTAssertEqual(notice.title?.string, .AppSettingsPrivacyTitle)
        XCTAssertNotNil(notice.accessoryView)
        let navigation = UINavigationController(rootViewController: subject)
        notice.onClick(navigation)
        let page = try XCTUnwrap(navigation.topViewController as? UIHostingController<CertBrowserInfo>)
        XCTAssertNil(page.rootView.onContinue)
        XCTAssertEqual(page.title, .AppSettingsPrivacyTitle)
        XCTAssertFalse(settings.contains { $0 is AppIconSetting })
        XCTAssertTrue(settings.contains { $0 is LicenseAndAcknowledgementsSetting })
        XCTAssertFalse(settings.contains { $0 is AppStoreReviewSetting || $0 is YourRightsSetting })
    }

    func testSupportAndDataCollectionSettingsRespectBuild() {
        let subject = createSubject()
        let settings = subject.generateSettings().flatMap { $0.children }

        XCTAssertTrue(settings.contains { $0 is ShowIntroductionSetting })
        XCTAssertEqual(settings.contains { $0 is OpenSupportPageSetting }, !AppInfo.isPersonalBuild)
        XCTAssertEqual(settings.contains { $0 is SendFeedbackSetting }, !AppInfo.isPersonalBuild)
        XCTAssertEqual(settings.contains { $0 is DefaultBrowserSetting }, !AppInfo.isPersonalBuild)
        XCTAssertEqual(settings.filter { $0 is SendDataSetting }.count, AppInfo.isPersonalBuild ? 0 : 5)
    }

    func testGenerateSettings_whenRetainedBySubject_subjectDeallocates() {
        let subject = createSubject()

        subject.settings = subject.generateSettings()

        XCTAssertFalse(subject.settings.isEmpty)
    }

    #if MOZ_CHANNEL_beta || MOZ_CHANNEL_developer
    func testInstallationFlowPicker_doesNotChangeStateBeforeSelection() throws {
        let settings = ResetHistorySettingsSpy(windowUUID: .XCTestDefaultUUID)
        let historyStore = ResetHistoryStoreMock()
        profile.prefs.setBool(true, forKey: PrefsKeys.installationProcessedKey)
        let subject = ResetInstallationHistorySetting(settings: settings,
                                                      historyStore: historyStore,
                                                      installationPrefs: profile.prefs)
        subject.theme = LightTheme()

        XCTAssertEqual(subject.title?.string, "Test installation flow")
        subject.onClick(nil)

        XCTAssertEqual(historyStore.resetCallCount, 0)
        XCTAssertEqual(historyStore.loadCallCount, 0)
        XCTAssertEqual(profile.prefs.boolForKey(PrefsKeys.installationProcessedKey), true)
        let alert = try XCTUnwrap(settings.alert)
        XCTAssertEqual(alert.title, "Test installation flow")
        XCTAssertEqual(alert.actions.map(\.title), ["New installation", "Reinstall", .CancelString])
        XCTAssertEqual(alert.actions.first?.style, .destructive)
        XCTAssertEqual(alert.actions.last?.style, .cancel)
    }

    func testNewInstallation_clearsHistoryAndMarksProcessingPending() {
        let settings = ResetHistorySettingsSpy(windowUUID: .XCTestDefaultUUID)
        let historyStore = ResetHistoryStoreMock()
        historyStore.state = .valid(InstallationHistory(installCounter: 4, lastSeenDate: Date()))
        profile.prefs.setBool(true, forKey: PrefsKeys.installationProcessedKey)
        profile.prefs.setInt(1, forKey: PrefsKeys.IntroSeen)
        let subject = ResetInstallationHistorySetting(settings: settings,
                                                      historyStore: historyStore,
                                                      installationPrefs: profile.prefs)

        subject.prepare(.newInstallation)

        XCTAssertEqual(historyStore.resetCallCount, 1)
        XCTAssertEqual(historyStore.state, .missing)
        XCTAssertEqual(profile.prefs.boolForKey(PrefsKeys.installationProcessedKey), false)
        XCTAssertEqual(profile.prefs.intForKey(PrefsKeys.IntroSeen), 1)
        XCTAssertEqual(settings.alert?.title, "New installation ready")
    }

    func testReinstall_preservesHistoryAndMarksProcessingPending() {
        let settings = ResetHistorySettingsSpy(windowUUID: .XCTestDefaultUUID)
        let historyStore = ResetHistoryStoreMock()
        let history = InstallationHistory(installCounter: 4, lastSeenDate: Date(timeIntervalSince1970: 60))
        historyStore.state = .valid(history)
        profile.prefs.setBool(true, forKey: PrefsKeys.installationProcessedKey)
        let subject = ResetInstallationHistorySetting(settings: settings,
                                                      historyStore: historyStore,
                                                      installationPrefs: profile.prefs)

        subject.prepare(.reinstall)

        XCTAssertEqual(historyStore.resetCallCount, 0)
        XCTAssertEqual(historyStore.state, .valid(history))
        XCTAssertEqual(profile.prefs.boolForKey(PrefsKeys.installationProcessedKey), false)
        XCTAssertEqual(settings.alert?.title, "Reinstall ready")
    }

    func testReinstall_withoutValidHistory_doesNotResetProcessing() {
        let settings = ResetHistorySettingsSpy(windowUUID: .XCTestDefaultUUID)
        let historyStore = ResetHistoryStoreMock()
        profile.prefs.setBool(true, forKey: PrefsKeys.installationProcessedKey)
        let subject = ResetInstallationHistorySetting(settings: settings,
                                                      historyStore: historyStore,
                                                      installationPrefs: profile.prefs)

        for state in [InstallationHistoryState.missing, .corrupt] {
            historyStore.state = state
            subject.prepare(.reinstall)

            XCTAssertEqual(historyStore.resetCallCount, 0)
            XCTAssertEqual(profile.prefs.boolForKey(PrefsKeys.installationProcessedKey), true)
            XCTAssertEqual(settings.alert?.title, "Installation history needed")
        }
    }

    func testInstallationFlow_whenKeychainFails_doesNotResetProcessing() {
        let settings = ResetHistorySettingsSpy(windowUUID: .XCTestDefaultUUID)
        let historyStore = ResetHistoryStoreMock()
        historyStore.error = InstallationHistoryError.invalidValue
        profile.prefs.setBool(true, forKey: PrefsKeys.installationProcessedKey)
        let subject = ResetInstallationHistorySetting(settings: settings,
                                                      historyStore: historyStore,
                                                      installationPrefs: profile.prefs)

        for flow in [ResetInstallationHistorySetting.Flow.newInstallation, .reinstall] {
            subject.prepare(flow)

            XCTAssertEqual(profile.prefs.boolForKey(PrefsKeys.installationProcessedKey), true)
            XCTAssertEqual(settings.alert?.title, "Could not prepare installation flow")
        }
    }

    func testInstallationDetails_whenHistoryExists_showsValuesWithoutChangingHistory() {
        let settings = ResetHistorySettingsSpy(windowUUID: .XCTestDefaultUUID)
        let historyStore = ResetHistoryStoreMock()
        historyStore.state = .valid(InstallationHistory(installCounter: 4, lastSeenDate: Date(timeIntervalSince1970: 60)))
        profile.prefs.setBool(true, forKey: PrefsKeys.installationProcessedKey)
        let subject = InstallationDetailsSetting(settings: settings,
                                                 historyStore: historyStore,
                                                 installationPrefs: profile.prefs)

        let message = subject.details()

        XCTAssertTrue(message.contains("Processing: Complete"))
        XCTAssertTrue(message.contains("Install count: 4"))
        XCTAssertTrue(message.contains("Last seen (UTC): 1970-01-01T00:01:00Z"))
        XCTAssertEqual(historyStore.loadCallCount, 1)
        XCTAssertEqual(historyStore.resetCallCount, 0)
    }

    func testInstallationDetails_whenValuesAreUnavailable_showsTheirStates() {
        let settings = ResetHistorySettingsSpy(windowUUID: .XCTestDefaultUUID)
        let historyStore = ResetHistoryStoreMock()
        let subject = InstallationDetailsSetting(settings: settings,
                                                 historyStore: historyStore,
                                                 installationPrefs: profile.prefs)
        profile.prefs.setBool(false, forKey: PrefsKeys.installationProcessedKey)

        let missingMessage = subject.details()

        XCTAssertTrue(missingMessage.contains("Processing: Pending"))
        XCTAssertTrue(missingMessage.contains("Retained history: Missing"))
        historyStore.state = .corrupt
        profile.prefs.removeObjectForKey(PrefsKeys.installationProcessedKey)

        let corruptMessage = subject.details()

        XCTAssertTrue(corruptMessage.contains("Processing: Not initialized"))
        XCTAssertTrue(corruptMessage.contains("Retained history: Corrupt"))
        historyStore.error = NSError(domain: "Test", code: 1, userInfo: [NSLocalizedDescriptionKey: "History locked"])

        let errorMessage = subject.details()

        XCTAssertTrue(errorMessage.contains("History locked"))
        XCTAssertFalse(errorMessage.contains("Install count:"))
        XCTAssertEqual(historyStore.resetCallCount, 0)
    }
    #endif

    // MARK: - Helper
    private func createSubject() -> AppSettingsTableViewController {
        let subject = AppSettingsTableViewController(
            with: profile,
            and: tabManager,
            settingsDelegate: mockSettingsDelegate,
            parentCoordinator: mockParentCoordinator,
            gleanUsageReportingMetricsService: mockGleanUsageReportingMetricsService,
            appAuthenticator: appAuthenticator,
            applicationHelper: applicationHelper
        )
        trackForMemoryLeaks(subject)
        return subject
    }
}

#if MOZ_CHANNEL_beta || MOZ_CHANNEL_developer
@MainActor
private final class ResetHistorySettingsSpy: SettingsTableViewController {
    private(set) var alert: UIAlertController?

    override func present(_ viewControllerToPresent: UIViewController,
                          animated flag: Bool,
                          completion: (() -> Void)? = nil) {
        alert = viewControllerToPresent as? UIAlertController
    }
}

@MainActor
private final class ResetHistoryStoreMock: InstallationHistoryStoring {
    var state: InstallationHistoryState = .missing
    var error: Error?
    private(set) var loadCallCount = 0
    private(set) var resetCallCount = 0

    func load() throws -> InstallationHistoryState {
        loadCallCount += 1
        if let error { throw error }
        return state
    }

    func save(_ history: InstallationHistory) throws {
        XCTFail("Reset must not save history")
    }

    func resetForTesting() throws {
        resetCallCount += 1
        if let error { throw error }
        state = .missing
    }
}
#endif
