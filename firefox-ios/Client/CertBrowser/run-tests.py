#!/usr/bin/env python3
"""Run the CertBrowser regression suite on a disposable iPhone simulator."""
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[3]
UNITS = """
ClientTests/AdBlockerSettingTests
ClientTests/AddressBarStateTests
ClientTests/AddressToolbarContainerLensTests
ClientTests/AppLaunchUtilTests
ClientTests/AppSettingsTableViewControllerTests
ClientTests/AppleIntelligenceUtilTests
ClientTests/BlockedTrackersFooterViewTests
ClientTests/BlockedTrackersTableViewControllerTests
ClientTests/BookmarksViewControllerTests
ClientTests/BreachAlertsTests
ClientTests/BrowserProfileRemoteSettingsTests
ClientTests/BrowserViewControllerTests
ClientTests/BrowserViewControllerWebViewDelegateTests
ClientTests/BrowsingSettingsViewControllerTests
ClientTests/ConversionActivityLoggerTests
ClientTests/ConversionDataManagerTests
ClientTests/ConversionEventTrackerTests
ClientTests/DownloadHelperTests
ClientTests/DownloadTests
ClientTests/ExperimentsTests
ClientTests/FeatureFlagsProviderTests
ClientTests/GleanLifecycleObserverTests
ClientTests/HTTPDownloadTests
ClientTests/HomepageStateTests
ClientTests/HomepageViewControllerTests
ClientTests/LaunchCoordinatorTests
ClientTests/MerinoProviderTests
ClientTests/MinistryCertificateTrustTests
ClientTests/NimbusOnboardingKitFeatureLayerTests
ClientTests/NotificationSurfaceManagerTests
ClientTests/PasswordManagerViewModelTests
ClientTests/RouteBuilderTests
ClientTests/RouteTests
ClientTests/SearchEnginesManagerTests
ClientTests/SearchSettingsTableViewControllerTests
ClientTests/SearchViewControllerTest
ClientTests/SearchViewModelTests
ClientTests/ShareManagerTests
ClientTests/StringExtensionsTests
ClientTests/SummarizerPrefsMigrationTests
ClientTests/TabTrayCoordinatorTests
ClientTests/TabTrayViewControllerTests
ClientTests/TelemetryContextualIdentifierTests
ClientTests/TelemetryWrapperTests
ClientTests/TemporaryDocumentTests
ClientTests/TermsOfUseLinkTypeTests
ClientTests/ToolbarMiddlewareTests
ClientTests/ToolbarStateTests
ClientTests/TopSitesHelperTests
ClientTests/TopSitesManagerTests
ClientTests/TopSitesMiddlewareTests
ClientTests/TopSitesSettingsViewControllerTests
ClientTests/TrailingPageActionsBuilderTests
ClientTests/UserFeaturePreferenceManagerTests
ClientTests/VPNMiddlewareTests
ClientTests/VPNStatusPillPresenterTests
ClientTests/VersionSettingTests
CommonTests/ProfileContainerTests
SiteImageViewTests/FaviconFetcherTests
""".split()
UI = """
XCUITests/ActivityStreamTest/testAddToShortcutsOpensSavedWebsite
XCUITests/BookmarksTests/testPersonalBookmarkAndTabSurviveRelaunch
XCUITests/LoginTest/testLoginFreshInstallMessage
XCUITests/LoginTest/testPersonalLoginSurvivesRelaunch
XCUITests/NavigationTest/testDownloadLink
XCUITests/NavigationTest/testLongTapFirefoxIconAppIcon
XCUITests/PrivateBrowsingTest/testPrivateTabDoesNotTrackHistory
XCUITests/PrivateBrowsingTest/testWhoMightSeeMyActivityLink
XCUITests/SettingsTests/testHelpOpensSUMOInTab
XCUITests/SettingsTests/testPersonalCertificateSettings
XCUITests/SettingsTests/testPersonalPrivacyExplainsTrust
XCUITests/SettingsTests/testSettingsCrashReportsOption
XCUITests/SettingsTests/testSettingsOptionSubtitlesDarkMode
XCUITests/SettingsTests/testSettingsOptionSubtitlesDarkModeLandscape
XCUITests/SettingsTests/testSettingsOptionSubtitlesLandspace
XCUITests/TrackingProtectionTests/testMinistryCertificateSealOpensDetailsAndClearsAfterNavigation
XCUITests/TrackingProtectionTests/testMinistryCertificateTrustCanBeDisabledOnRelaunch
XCUITests/TrackingProtectionTests/testPersonalPrivateBankNavigation
XCUITests/TrackingProtectionTests/testPersonalWelcomeAndCertificateShortcut
XCUITests/TrackingProtectionTests/testSberShortcutUsesVerifiedCertificate
XCUITests/TrackingProtectionTests/testVTBShortcutUsesVerifiedCertificate
""".split()


def output(*args):
    return subprocess.check_output(args, text=True).strip()


def boot(device):
    subprocess.run(["xcrun", "simctl", "bootstatus", device, "-b"], check=True, stdout=subprocess.DEVNULL)


def check_results(bundle, selected):
    report = json.loads(output("xcrun", "xcresulttool", "get", "test-results", "tests", "--path", bundle))
    pending = {name.split("/", 1)[1] for name in selected}
    nodes = report["testNodes"]
    count = 0
    while nodes:
        node = nodes.pop()
        nodes.extend(node.get("children", []))
        if node["nodeType"] != "Test Case":
            continue
        name = node["nodeIdentifier"].removesuffix("()")
        if node["result"] != "Passed":
            raise RuntimeError(f"{name} — {node['result']}")
        pending.discard(name)
        pending.discard(name.split("/")[0])
        count += 1
    if pending:
        raise RuntimeError(f"Missing test cases or classes: {sorted(pending)}")
    print(f"Passed: {count}", flush=True)


def test(device, plan, selected, build=True):
    directory = Path(tempfile.mkdtemp(prefix="certbrowser-tests-"))
    bundle = directory / "tests.xcresult"
    print(f"{plan} — {bundle}", flush=True)
    try:
        subprocess.run([
            "xcodebuild", "test" if build else "test-without-building", "-quiet",
            "-project", "firefox-ios/Client.xcodeproj", "-scheme", "Fennec",
            "-destination", f"platform=iOS Simulator,id={device}",
            "-parallel-testing-enabled", "NO", "-testPlan", plan, "-resultBundlePath", bundle,
            *[f"-only-testing:{name}" for name in selected],
        ], cwd=ROOT, check=True)
        check_results(bundle, selected)
    except BaseException:
        print(f"Diagnostics: {directory}", flush=True)
        raise
    else:
        shutil.rmtree(directory)


def app_id(device):
    apps = output("xcrun", "simctl", "listapps", device)
    metadata = json.loads(subprocess.check_output(["plutil", "-convert", "json", "-o", "-", "-"], input=apps, text=True))
    app, = [key for key, info in metadata.items() if info.get("CFBundleDisplayName") == "CertBrowser"]
    return app


def downloads(device):
    container = Path(output("xcrun", "simctl", "get_app_container", device, app_id(device), "data"))
    return list((container / "Documents/Downloads").glob("spisok-gorodov-dostavka*.pdf"))


def check_pdf(path):
    subprocess.run(["xcrun", "swift", "-", path], check=True, text=True, input="""
import Foundation
import CoreGraphics
let url = URL(fileURLWithPath: CommandLine.arguments[1])
guard let pdf = CGPDFDocument(url as CFURL), pdf.numberOfPages > 0, pdf.page(at: 1) != nil else {
    print("Invalid PDF", url.lastPathComponent)
    exit(1)
}
print("PDF pages:", pdf.numberOfPages)
""")


def main():
    device = output("xcrun", "simctl", "create", "CertBrowser tests", "com.apple.CoreSimulator.SimDeviceType.iPhone-16")
    try:
        boot(device)
        for key, value in [("AppleLanguages", ["-array", "en-US"]), ("AppleLocale", ["en_US"]),
                           ("AppleKeyboards", ["-array", "en_US@sw=QWERTY;hw=Automatic", "emoji@sw=Emoji"])]:
            output("xcrun", "simctl", "spawn", device, "defaults", "write", "NSGlobalDomain", key, *value)
        output("xcrun", "simctl", "shutdown", device)
        boot(device)
        test(device, "UnitTest", UNITS)
        # Unit tests can mark password onboarding as seen. Start UI tests with a new container.
        output("xcrun", "simctl", "uninstall", device, app_id(device))
        test(device, "FullFunctionalTestPlan", UI)
        test(device, "FullFunctionalTestPlan", [
            "XCUITests/TrackingProtectionTests/testPersonalDownloadWithDisabledRoot",
        ], build=False)
        if downloads(device):
            raise RuntimeError("The bank PDF was saved with trust disabled")

        # Isolate the two system passcode prompts on iOS 27.
        output("xcrun", "simctl", "shutdown", device)
        boot(device)
        test(device, "FullFunctionalTestPlan", [
            "XCUITests/LoginTest/testPersonalManualLoginStoresEnteredValues",
            "XCUITests/TrackingProtectionTests/testPersonalDownloadWithBundledRoot",
        ], build=False)
        pdf, = downloads(device)
        check_pdf(pdf)
    finally:
        subprocess.run(["xcrun", "simctl", "shutdown", device], check=False)
        output("xcrun", "simctl", "delete", device)


if __name__ == "__main__":
    main()
