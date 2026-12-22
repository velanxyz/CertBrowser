// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common

enum CertBrowserFeaturePolicy: Sendable {
    case firefox
    case certBrowser

    static let current: Self = AppInfo.isPersonalBuild ? .certBrowser : .firefox

    var allowsMozillaSupport: Bool { self == .firefox }
    var allowsBreachAlerts: Bool { self == .firefox }
    var allowsMessagingRefresh: Bool { self == .firefox }
    var allowsTopSitesWidget: Bool { self == .firefox }
    var allowsStories: Bool { self == .firefox }
    var allowsAppleSummarizer: Bool { self == .firefox }

    func allows(_ flag: FeatureFlagID) -> Bool {
        guard self == .certBrowser else { return true }
        switch flag {
        case .tosFeature, .touFeature, .touNotificationRedesign, .checkForReinstalls,
             .videoIntroOnboarding, .multiDayOnboarding, .firefoxJpGuideDefaultSite,
             .vpnFeature, .vpnLeakGuardToast, .vpnOnboardingSheet, .vpnReconnectAtLaunch, .vpnStatusPill,
             .relayIntegration,
             .quickAnswers, .quickAnswersOptInRedesign, .quickAnswersFollowUp, .quickAnswersReturnToAnswer,
             .aiKillSwitch, .hostedSummarizer, .hostedSummarizerShakeGesture, .hostedSummarizerToolbarEntrypoint,
             .summarizerAppAttestAuth, .summarizerLanguageExpansion, .summarizerPermissiveGuardrails,
             .adsClient, .hntSponsoredShortcuts, .homepageStoryCategories, .firefoxSuggestFeature,
             .trendingSearches, .googleLens, .googleLensSearchInterstitial, .foxDash, .microsurvey,
             .sentFromFirefox, .sentFromFirefoxTreatmentA, .reportBrokenSite, .improvedAppStoreReviewTriggerFeature:
            return false
        default:
            return true
        }
    }
}
