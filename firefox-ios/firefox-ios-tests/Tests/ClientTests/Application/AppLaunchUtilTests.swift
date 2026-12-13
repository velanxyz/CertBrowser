// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Shared
import XCTest

@testable import Client

@MainActor
final class AppLaunchUtilTests: XCTestCase {
    var profile: MockProfile!

    override func setUp() async throws {
        try await super.setUp()
        DependencyHelperMock().bootstrapDependencies()
        TelemetryContextualIdentifier.clearUserDefaults()
        profile = makeProfile()
    }

    override func tearDown() async throws {
        DependencyHelperMock().reset()
        TelemetryContextualIdentifier.clearUserDefaults()
        profile = nil
        try await super.tearDown()
    }

    func testPersonalStartupLeavesLegacySummarizerLanguageUntouched() throws {
        try XCTSkipUnless(AppInfo.isPersonalBuild)
        profile.prefs.setString("ru", forKey: PrefsKeys.Summarizer.legacySelectedLanguage)
        createSubject().setUpPreLaunchDependencies()
        XCTAssertEqual(profile.prefs.stringForKey(PrefsKeys.Summarizer.legacySelectedLanguage), "ru")
        XCTAssertNil(profile.prefs.stringForKey(PrefsKeys.Summarizer.selectedLanguage))
    }

    func testDisabledAccountsUnblockStartup() {
        AppEventQueue.reset()
        defer { AppEventQueue.reset() }
        AppEventQueue.establishDependencies(for: .startupFlowComplete, against: [.accountManagerInitialized])

        createSubject().startFirefoxAccounts(enabled: false)

        XCTAssertTrue(AppEventQueue.hasSignalled(.startupFlowComplete))
    }

    // MARK: Telemetry contextual identifier setup

    func testGivenTosEnabled_WhenTosAccepted_ThenContextIdRespectsBuild() {
        profile.prefs.setInt(1, forKey: PrefsKeys.TermsOfServiceAccepted)
        setupNimbusToSForTesting(isEnabled: true)
        let subject = createSubject()
        subject.setUpPreLaunchDependencies()

        XCTAssertEqual(TelemetryContextualIdentifier.contextId != nil, !AppInfo.isPersonalBuild)
    }

    func testGivenTosEnabled_WhenTosNotAccepted_ThenContextIdRespectsBuild() {
        profile.prefs.setInt(0, forKey: PrefsKeys.TermsOfServiceAccepted)
        setupNimbusToSForTesting(isEnabled: true)
        let subject = createSubject()
        subject.setUpPreLaunchDependencies()

        XCTAssertEqual(TelemetryContextualIdentifier.contextId != nil, !AppInfo.isPersonalBuild)
    }

    func testGivenTosDisabled_ThenContextIdRespectsBuild() {
        setupNimbusToSForTesting(isEnabled: false)
        let subject = createSubject()
        subject.setUpPreLaunchDependencies()

        XCTAssertEqual(TelemetryContextualIdentifier.contextId != nil, !AppInfo.isPersonalBuild)
    }

    func testPersonalBuildClearsPreviousContextIdDespiteStoredConsent() throws {
        try XCTSkipUnless(AppInfo.isPersonalBuild)
        profile.prefs.setBool(true, forKey: PrefsKeys.TermsOfUseAccepted)
        profile.prefs.setBool(true, forKey: AppConstants.prefSendUsageData)
        profile.prefs.setBool(true, forKey: AppConstants.prefSendDailyUsagePing)
        TelemetryContextualIdentifier.contextId = UUID().uuidString

        createSubject().setUpPreLaunchDependencies()

        XCTAssertNil(TelemetryContextualIdentifier.contextId)
        XCTAssertFalse(TelemetryWrapper().shouldSendDailyUsagePing(prefs: profile.prefs))
    }

    // MARK: Helper methods

    func createSubject() -> AppLaunchUtil {
        let subject = AppLaunchUtil(profile: profile)
        return subject
    }

    private func setupNimbusToSForTesting(isEnabled: Bool) {
        FxNimbus.shared.features.tosFeature.with { _ in
            return TosFeature(
                status: isEnabled
            )
        }
    }
}
