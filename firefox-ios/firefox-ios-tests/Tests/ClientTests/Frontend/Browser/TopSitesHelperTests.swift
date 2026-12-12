// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import MozillaAppServices
import Shared
import Storage
import XCTest
import SiteImageView

@testable import Client

class TopSitesHelperTests: XCTestCase {
    private let faviconResource: SiteResource = .remoteURL(url: URL(string: "https://mozilla.org/favicon.ico")!)
    private static let defaultSuggestedSitesCount = 4
    private var profile: MockProfile!

    override func setUp() async throws {
        try await super.setUp()
        profile = makeProfile()
        await DependencyHelperMock().bootstrapDependencies(injectedProfile: profile)
    }

    override func tearDown() async throws {
        DependencyHelperMock().reset()
        profile = nil
        try await super.tearDown()
    }

    func createSubject(
        mockPinnedSites: Bool,
        frecencySitesToAdd: [Site] = [],
        pinnedSites: [Site] = [],
        personalBuild: Bool = false
    ) -> TopSitesProviderImplementation {
        let pinnedSiteFetcher: PinnedSites
        if mockPinnedSites {
            let mock = PinnedSitesMock()
            let cursor = SiteCursorMock()
            cursor.sites = pinnedSites
            mock.pinnedResponse = Maybe(success: cursor)
            pinnedSiteFetcher = mock
        } else {
            pinnedSiteFetcher = profile.pinnedSites
        }
        let places = profile.places
        addFrecencySitesToPlaces(frecencySitesToAdd, places: places)

        let subject = TopSitesProviderImplementation(placesFetcher: places,
                                                     pinnedSiteFetcher: pinnedSiteFetcher,
                                                     prefs: profile.prefs,
                                                     personalBuild: personalBuild)
        return subject
    }

    @MainActor
    private func loadPersonalShortcuts() async -> [Site] {
        let subject = createSubject(mockPinnedSites: false, personalBuild: true)
        XCTAssertTrue(subject.defaultTopSites(profile.prefs).isEmpty)
        return await withCheckedContinuation { continuation in
            subject.getTopSites { [subject] sites in
                withExtendedLifetime(subject) { continuation.resume(returning: sites ?? []) }
            }
        }
    }

    @MainActor
    func testPersonalPinsAreOrdinaryShortcutsAndStayUnpinnedAfterRemoval() async throws {
        let pins = await loadPersonalShortcuts()
        XCTAssertEqual(pins.map(\.url), [
            "https://online.vtb.ru/", "https://www.tbank.ru/auth/login/", "https://online.sberbank.ru/"
        ])
        XCTAssertEqual(pins.map(\.title), ["ВТБ", "Т-Банк", "Сбербанк"])
        XCTAssertTrue(pins.allSatisfy { $0.isPinnedSite && $0.faviconResource == nil })
        try await profile.pinnedSites.remove(pinnedSite: XCTUnwrap(pins.first))
        let restored = await loadPersonalShortcuts()
        XCTAssertEqual(restored.map(\.url), pins.dropFirst().map(\.url))
    }

    @MainActor
    func testPersonalPinsPreserveUserChoiceAndRemovedSuggestions() async throws {
        let existing = Site.createBasicSite(url: "https://www.tbank.ru/", title: "My bank")
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            profile.pinnedSites.addPinnedTopSite(existing) { continuation.resume(with: $0) }
        }
        let subject = createSubject(mockPinnedSites: false, personalBuild: true)
        profile.prefs.setObject(["https://online.sberbank.ru/"], forKey: subject.defaultSuggestedSitesKey)
        let pins = await loadPersonalShortcuts()
        XCTAssertEqual(pins.map(\.url), [existing.url, "https://online.vtb.ru/"])
        XCTAssertEqual(pins.first?.title, existing.title)
    }

    @MainActor
    func testGetTopSites_withError_completesWithZeroSites() {
        let expectation = expectation(description: "Expect top sites to be fetched")
        let subject = createSubject(mockPinnedSites: false)

        subject.getTopSites { sites in
            guard let sites = sites else {
                XCTFail("Has no sites")
                return
            }
            XCTAssertEqual(sites.count, Self.defaultSuggestedSitesCount, "Contains default sites")
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1, handler: nil)
    }

    @MainActor
    func testGetTopSites_withFrecencyError_completesWithPinnedSites() {
        let expectation = expectation(description: "Expect top sites to be fetched")
        let subject = createSubject(mockPinnedSites: true, pinnedSites: defaultPinnedSites)

        subject.getTopSites { sites in
            guard let sites = sites else {
                XCTFail("Has no sites")
                return
            }
            XCTAssertEqual(
                sites.count,
                Self.defaultSuggestedSitesCount + 2,
                "Contains default sites and two pinned sites"
            )
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1, handler: nil)
    }

    @MainActor
    func testGetTopSites_withPinnedSitesError_completesWithFrecencySites() {
        let expectation = expectation(description: "Expect top sites to be fetched")
        let subject = createSubject(
            mockPinnedSites: true,
            frecencySitesToAdd: defaultFrecencySites
        )

        subject.getTopSites { sites in
            guard let sites = sites else {
                XCTFail("Has no sites")
                return
            }
            XCTAssertEqual(
                sites.count,
                Self.defaultSuggestedSitesCount + 2,
                "Contains default sites and 2 frecency sites"
            )
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1, handler: nil)
    }

    @MainActor
    func testGetTopSites_filterHideSearchParam() {
        let expectation = expectation(description: "Expect top sites to be fetched")
        let sites = defaultFrecencySites + [
            Site.createBasicSite(url: "https://frecencySponsoredSite.com/page?mfadid=adm",
                                 title: "A sponsored title")
        ]
        let subject = createSubject(mockPinnedSites: true, frecencySitesToAdd: sites)

        subject.getTopSites { sites in
            guard let sites = sites else {
                XCTFail("Has no sites")
                return
            }
            XCTAssertEqual(
                sites.count,
                Self.defaultSuggestedSitesCount + 2,
                "Contains default sites and 2 frecency sites, no sponsored urls"
            )
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1, handler: nil)
    }

    @MainActor
    func testGetTopSites_removesDuplicates() {
        let expectation = expectation(description: "Expect top sites to be fetched")
        let sites = defaultFrecencySites + defaultFrecencySites

        let subject = createSubject(mockPinnedSites: true, frecencySitesToAdd: sites)

        subject.getTopSites { sites in
            guard let sites = sites else {
                XCTFail("Has no sites")
                return
            }
            XCTAssertEqual(
                sites.count,
                Self.defaultSuggestedSitesCount + 2,
                "Contains default sites and 2 frecency sites, no frecency duplicates"
            )
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1, handler: nil)
    }

    @MainActor
    func testGetTopSites_defaultSitesHavePrecedenceOverFrecency() {
        let expectation = expectation(description: "Expect top sites to be fetched")
        let sites = [Site.createBasicSite(url: "https://facebook.com", title: "Facebook")]
        let subject = createSubject(mockPinnedSites: true, frecencySitesToAdd: sites)

        subject.getTopSites { sites in
            guard let sites = sites else {
                XCTFail("Has no sites")
                return
            }
            XCTAssertEqual(
                sites.count,
                Self.defaultSuggestedSitesCount,
                "Contains only default sites, no duplicates of defaults sites"
            )
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1, handler: nil)
    }

    @MainActor
    func testGetTopSites_pinnedSitesHasPrecedenceOverDefaultTopSites() {
        let expectation = expectation(description: "Expect top sites to be fetched")
        let subject = createSubject(
            mockPinnedSites: true,
            pinnedSites: [
                Site.createPinnedSite(fromSite: Site.createBasicSite(url: "https://facebook.com", title: "Facebook"))
            ]
        )

        subject.getTopSites { sites in
            guard let sites = sites else {
                XCTFail("Has no sites")
                return
            }
            XCTAssertEqual(
                sites.count,
                Self.defaultSuggestedSitesCount,
                "Contains default sites, and one pinned site that replaced the default site"
            )
            expectation.fulfill()
        }

        waitForExpectations(timeout: 1, handler: nil)
    }
}

// MARK: - Tests data
extension TopSitesHelperTests {
    var defaultPinnedSites: [Site] {
        return [
            Site.createPinnedSite(
                fromSite: Site.createBasicSite(
                    url: "https://apinnedsite.com/",
                    title: "a pinned site title",
                    faviconResource: faviconResource
                )
            ),
            Site.createPinnedSite(
                fromSite: Site.createBasicSite(
                    url: "https://apinnedsite2.com/",
                    title: "a pinned site title2",
                    faviconResource: faviconResource
                )
            )
        ]
    }

    var defaultFrecencySites: [Site] {
        return [
            Site.createBasicSite(url: "https://frecencySite.com/1/", title: "a frecency site"),
            Site.createBasicSite(url: "https://anotherWebSite.com/2/", title: "Another website")
        ]
    }

    func addFrecencySitesToPlaces(_ sites: [Site], places: RustPlaces) {
        for site in sites {
            let visit = VisitObservation(url: site.url, title: site.title, visitType: .link)
            // force synchronous call
            _ = places.applyObservation(visitObservation: visit).value
        }
    }
}

// TODO: FXIOS-13300 - Refactor Cursor and it's subclasses to be concurrency safe
// MARK: - SiteCursorMock
private class SiteCursorMock: Cursor<Site>, @unchecked Sendable {
    var sites = [Site]()
    override func asArray() -> [Site] {
        return sites
    }
}

// MARK: - MockablePinnedSites
private class PinnedSitesMock: MockablePinnedSites, @unchecked Sendable {
    struct Error: MaybeErrorType {
        let description = "Error"
    }

    var pinnedResponse: Maybe<Cursor<Site>> = Maybe(failure: Error())
    override func getPinnedTopSites() -> Deferred<Maybe<Cursor<Site>>> {
        let deferred = Deferred<Maybe<Cursor<Site>>>()
        deferred.fill(pinnedResponse)
        return deferred
    }
}
