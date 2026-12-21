// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import Shared
import XCTest

@testable import Client

final class FeatureFlagsProviderTests: XCTestCase {
    private var prefs: MockProfilePrefs!
    private var mockLayer: MockNimbusFeatureFlagLayer!
    private var subject: FeatureFlagsProvider!

    override func setUp() {
        super.setUp()
        prefs = MockProfilePrefs()
        mockLayer = MockNimbusFeatureFlagLayer()
        subject = FeatureFlagsProvider(prefs: prefs, policy: .firefox, backendLayer: mockLayer)
    }

    override func tearDown() {
        prefs = nil
        mockLayer = nil
        subject = nil
        super.tearDown()
    }

    // MARK: - isEnabled with mock layer

    func testCertBrowserDisablesServicesBeforeReadingNimbusOrDebugOverrides() throws {
        let provider = FeatureFlagsProvider(prefs: prefs, policy: .certBrowser, backendLayer: mockLayer)
        let flags: Set<FeatureFlagID> = [
            .vpnFeature, .vpnLeakGuardToast, .vpnOnboardingSheet, .vpnReconnectAtLaunch, .vpnStatusPill,
            .tosFeature, .touFeature, .touNotificationRedesign, .checkForReinstalls,
            .videoIntroOnboarding, .multiDayOnboarding, .firefoxJpGuideDefaultSite,
            .quickAnswers, .quickAnswersOptInRedesign, .quickAnswersFollowUp, .quickAnswersReturnToAnswer,
            .aiKillSwitch, .hostedSummarizer, .hostedSummarizerShakeGesture, .hostedSummarizerToolbarEntrypoint,
            .summarizerAppAttestAuth, .summarizerLanguageExpansion, .summarizerPermissiveGuardrails,
            .relayIntegration, .googleLens, .googleLensSearchInterstitial, .foxDash, .homepageStoryCategories,
            .adsClient, .hntSponsoredShortcuts, .firefoxSuggestFeature, .trendingSearches, .microsurvey,
            .sentFromFirefox, .sentFromFirefoxTreatmentA, .reportBrokenSite, .improvedAppStoreReviewTriggerFeature
        ]
        mockLayer.enabledFlags = flags
        let key = try XCTUnwrap(FeatureFlagID.vpnFeature.debugKey)
        prefs.setBool(true, forKey: key)
        for flag in flags {
            XCTAssertFalse(provider.isEnabled(flag), flag.rawValue)
        }
        XCTAssertTrue(mockLayer.checkedFlags.isEmpty)
        provider.setDebugOverride(.vpnFeature, to: false)
        XCTAssertEqual(prefs.boolForKey(key), true)
    }

    func testBuildPoliciesForSupportSummariesStoriesMessagingAndWidgets() {
        XCTAssertFalse(CertBrowserFeaturePolicy.certBrowser.allowsMozillaSupport)
        XCTAssertFalse(CertBrowserFeaturePolicy.certBrowser.allowsAppleSummarizer)
        XCTAssertFalse(CertBrowserFeaturePolicy.certBrowser.allowsStories)
        XCTAssertFalse(CertBrowserFeaturePolicy.certBrowser.allowsMessagingRefresh)
        XCTAssertFalse(CertBrowserFeaturePolicy.certBrowser.allowsTopSitesWidget)
        XCTAssertTrue(CertBrowserFeaturePolicy.firefox.allowsMessagingRefresh)
        XCTAssertTrue(CertBrowserFeaturePolicy.firefox.allowsTopSitesWidget)
    }

    func testCertBrowserPreservesUnrelatedFirefoxFeatures() {
        let provider = FeatureFlagsProvider(prefs: prefs, policy: .certBrowser, backendLayer: mockLayer)
        mockLayer.enabledFlags = [.adBlocker, .translation, .tabGroups]
        XCTAssertTrue(provider.isEnabled(.translation))
        XCTAssertTrue(provider.isEnabled(.adBlocker))
        XCTAssertTrue(provider.isEnabled(.tabGroups))
        XCTAssertFalse(provider.isEnabled(.bookmarksSearchFeature))
    }

    func testIsEnabled_layerReturnsTrue_returnsTrue() {
        mockLayer.enabledFlags = [.translation]

        XCTAssertTrue(subject.isEnabled(.translation))
    }

    func testIsEnabled_layerReturnsFalse_returnsFalse() {
        mockLayer.enabledFlags = []

        XCTAssertFalse(subject.isEnabled(.translation))
    }

    func testIsEnabled_passesPrefsToLayer() {
        _ = subject.isEnabled(.translation)

        XCTAssertEqual(mockLayer.checkedFlags, [.translation])
        guard let receivedPrefs = mockLayer.checkedPrefs.first as? MockProfilePrefs else {
            XCTFail("Expected layer to receive MockProfilePrefs")
            return
        }
        XCTAssertTrue(receivedPrefs === prefs)
    }

    // MARK: - Debug override behavior

    func testIsEnabled_debugOverrideTrue_overridesLayerFalse() {
        mockLayer.enabledFlags = []
        guard let debugKey = FeatureFlagID.translation.debugKey else {
            XCTFail("translation should have a debugKey")
            return
        }
        prefs.setBool(true, forKey: debugKey)

        #if MOZ_CHANNEL_beta || MOZ_CHANNEL_developer
        XCTAssertTrue(subject.isEnabled(.translation))
        #else
        XCTAssertFalse(subject.isEnabled(.translation))
        #endif
    }

    func testIsEnabled_debugOverrideFalse_overridesLayerTrue() {
        mockLayer.enabledFlags = [.translation]
        guard let debugKey = FeatureFlagID.translation.debugKey else {
            XCTFail("translation should have a debugKey")
            return
        }
        prefs.setBool(false, forKey: debugKey)

        #if MOZ_CHANNEL_beta || MOZ_CHANNEL_developer
        XCTAssertFalse(subject.isEnabled(.translation))
        #else
        XCTAssertTrue(subject.isEnabled(.translation))
        #endif
    }

    func testIsEnabled_flagWithoutDebugKey_ignoresPrefsAndReturnsLayerValue() {
        XCTAssertNil(FeatureFlagID.addressAutofillEdit.debugKey)
        mockLayer.enabledFlags = [.addressAutofillEdit]

        XCTAssertTrue(subject.isEnabled(.addressAutofillEdit))
    }

    func testIsEnabled_flagWithoutDebugKey_returnsFalseFromLayer() {
        XCTAssertNil(FeatureFlagID.addressAutofillEdit.debugKey)
        mockLayer.enabledFlags = []

        XCTAssertFalse(subject.isEnabled(.addressAutofillEdit))
    }

    // MARK: - setDebugOverride

    func testSetDebugOverride_flagWithDebugKey_writesToPrefs() {
        guard let debugKey = FeatureFlagID.translation.debugKey else {
            XCTFail("translation should have a debugKey")
            return
        }

        subject.setDebugOverride(.translation, to: true)

        XCTAssertEqual(prefs.boolForKey(debugKey), true)
    }

    func testSetDebugOverride_flagWithoutDebugKey_doesNotWriteToPrefs() {
        XCTAssertNil(FeatureFlagID.addressAutofillEdit.debugKey)

        subject.setDebugOverride(.addressAutofillEdit, to: true)

        // No key should have been written for this flag
        XCTAssertNil(prefs.boolForKey(
            FeatureFlagID.addressAutofillEdit.rawValue + PrefsKeys.FeatureFlags.DebugSuffixKey
        ))
    }

    // MARK: - MockNimbusFeatureFlags (FeatureFlagProviding) conformance

    func testMockFeatureFlagProvidingConformance() {
        let mock = MockNimbusFeatureFlags()
        mock.enabledFlags = [.translation]

        XCTAssertTrue(mock.isEnabled(.translation))
        XCTAssertFalse(mock.isEnabled(.reportBrokenSite))
    }
}

// MARK: - Test Helpers

final class MockNimbusFeatureFlagLayer: NimbusFeatureFlagLayerProviding, @unchecked Sendable {
    var enabledFlags: Set<FeatureFlagID> = []
    private(set) var checkedFlags: [FeatureFlagID] = []
    private(set) var checkedPrefs: [Prefs] = []

    func checkNimbusConfigFor(_ featureID: FeatureFlagID, with prefs: Prefs) -> Bool {
        checkedFlags.append(featureID)
        checkedPrefs.append(prefs)

        #if MOZ_CHANNEL_beta || MOZ_CHANNEL_developer
        if let debugKey = featureID.debugKey,
           let override = prefs.boolForKey(debugKey) {
            return override
        }
        #endif

        return enabledFlags.contains(featureID)
    }

    func checkStartAtHomeConfiguration() -> StartAtHome {
        return .afterFourHours
    }
}

final class MockNimbusFeatureFlags: FeatureFlagProviding, @unchecked Sendable {
    let policy = CertBrowserFeaturePolicy.firefox
    var enabledFlags: Set<FeatureFlagID> = []
    var debugOverrides: [FeatureFlagID: Bool] = [:]

    func isEnabled(_ flag: FeatureFlagID) -> Bool {
        enabledFlags.contains(flag)
    }

    func setDebugOverride(_ flag: FeatureFlagID, to value: Bool) {
        debugOverrides[flag] = value
    }
}
