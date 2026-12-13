// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import Security
import Shared
import UIKit
import XCTest
@testable import Client

final class MinistryCertificateTrustTests: XCTestCase {
    private let subject = MinistryCertificateTrust(preference: nil, personalBuild: true)
    private let host = "site.example"
    private let verificationDate = Date(timeIntervalSince1970: 1_735_689_600)

    func testRootReminderStagesAndDismissalAreBoundToOneRoot() {
        let expiry = verificationDate
        let prefs = MockProfilePrefs()
        let root = MinistryCertificateTrust.RootDetails(name: "First", expiry: expiry, fingerprint: "01")
        let reminder = RootExpiryReminder(root: root, prefs: prefs)
        let day: TimeInterval = 86_400
        let first = expiry.addingTimeInterval(-90 * day)
        let second = expiry.addingTimeInterval(-30 * day)
        XCTAssertNil(reminder.stage(at: first.addingTimeInterval(-1)))
        XCTAssertEqual(reminder.stage(at: first), .ninetyDays)
        reminder.dismiss(.ninetyDays)
        XCTAssertNil(reminder.stage(at: second.addingTimeInterval(-1)))
        XCTAssertEqual(reminder.stage(at: second), .thirtyDays)
        reminder.dismiss(.thirtyDays)
        XCTAssertNil(reminder.stage(at: expiry.addingTimeInterval(-1)))
        XCTAssertEqual(reminder.stage(at: expiry), .expired)
        reminder.dismiss(.expired)
        XCTAssertEqual(reminder.stage(at: expiry.addingTimeInterval(1)), .expired)

        let other = MinistryCertificateTrust.RootDetails(name: "New", expiry: expiry, fingerprint: "02")
        XCTAssertEqual(RootExpiryReminder(root: other, prefs: prefs).stage(at: second), .thirtyDays)
    }

    @MainActor
    func testWarningCanBeClosedUntilTheRootExpires() throws {
        let tomorrow = Date().addingTimeInterval(86_400)
        let root = MinistryCertificateTrust.RootDetails(name: "Test", expiry: tomorrow, fingerprint: "Test")
        let reminder = RootExpiryReminder(root: root, prefs: MockProfilePrefs())
        let banner = RootExpiryBanner(reminder: reminder)
        banner.refresh()
        let row = try XCTUnwrap(banner.subviews.first as? UIStackView)
        let close = try XCTUnwrap(row.arrangedSubviews.last as? UIButton)
        close.sendActions(for: .touchUpInside)
        XCTAssertTrue(banner.subviews.isEmpty)
        XCTAssertNil(reminder.stage(at: Date()))
        let oldRoot = MinistryCertificateTrust.RootDetails(name: "Old", expiry: .distantPast, fingerprint: "Test")
        let warning = RootExpiryBanner(reminder: RootExpiryReminder(root: oldRoot, prefs: reminder.prefs))
        warning.refresh()
        let expired = try XCTUnwrap(warning.subviews.first as? UIStackView)
        XCTAssertFalse(expired.arrangedSubviews.contains { $0 is UIButton })
    }

    func testCredential_whenChainMatchesAnchorAndHostname_returnsCredential() async throws {
        let root = try await makeRoot()
        let trust = try await makeTLSTrust(signedBy: root)
        XCTAssertFalse(SecTrustEvaluateWithError(trust, nil))

        let credential = subject.credential(for: trust, anchor: root.secCertificate)

        XCTAssertNotNil(credential)
        XCTAssertTrue(SecTrustEvaluateWithError(trust, nil))
    }

    func testCredential_whenHostnameDoesNotMatch_returnsNil() async throws {
        let root = try await makeRoot()
        let trust = try await makeTLSTrust(signedBy: root, requestedHost: "other.example")

        let credential = subject.credential(for: trust, anchor: root.secCertificate)

        XCTAssertNil(credential)
    }

    func testCredential_whenLeafIsExpired_returnsNil() async throws {
        let root = try await makeRoot()
        let expiredValidity = verificationDate.addingTimeInterval(-7_200)...verificationDate.addingTimeInterval(-3_600)
        let trust = try await makeTLSTrust(signedBy: root, validity: expiredValidity)

        let credential = subject.credential(for: trust, anchor: root.secCertificate)

        XCTAssertNil(credential)
    }

    func testCredential_whenChainHasDifferentRootWithSameName_returnsNil() async throws {
        let root = try await makeRoot()
        let otherRoot = try await makeRoot()
        let trust = try await makeTLSTrust(signedBy: otherRoot)

        let credential = subject.credential(for: trust, anchor: root.secCertificate)

        XCTAssertNil(credential)
    }

    func testCredential_whenDisabledOrOutsidePersonalBuild_doesNotExtendTrust() async throws {
        let root = try await makeRoot()
        let trust = try await makeTLSTrust(signedBy: root)
        let disabled = MinistryCertificateTrust(preference: false, personalBuild: true)
        let otherBuild = MinistryCertificateTrust(preference: true, personalBuild: false)

        XCTAssertNil(disabled.credential(for: trust, anchor: root.secCertificate))
        XCTAssertNil(otherBuild.credential(for: trust, anchor: root.secCertificate))
        XCTAssertFalse(SecTrustEvaluateWithError(trust, nil))
    }

    func testCredential_whenAlreadyTrusted_preservesOriginalTrust() async throws {
        let root = try await makeRoot()
        let trust = try await makeTLSTrust(signedBy: root)
        XCTAssertEqual(SecTrustSetAnchorCertificates(trust, [root.secCertificate] as CFArray), errSecSuccess)
        XCTAssertTrue(SecTrustEvaluateWithError(trust, nil))

        XCTAssertNil(subject.credential(for: trust, anchor: root.secCertificate))
        XCTAssertTrue(SecTrustEvaluateWithError(trust, nil))
    }

    func testPageIndicatorRechecksDomainAndOnlyAcceptsTheVerifiedRoot() async throws {
        let root = try await CertificateTestFactory.makeSelfSigned(commonName: "Root")
        let foreign = try await CertificateTestFactory.makeSelfSigned(commonName: "Root")
        let leaf = try await CertificateTestFactory.makeLeaf(commonName: host, signedBy: root, dnsName: host)
        let trust = try CertificateTestFactory.makeTrust(from: [leaf.secCertificate, root.secCertificate])
        XCTAssertEqual(SecTrustSetNetworkFetchAllowed(trust, false), errSecSuccess)
        let page = MinistryCertificateTrust.PageTrust(value: trust)
        let verified = subject.verifiedChain(for: page, host: host, anchor: root.secCertificate)

        XCTAssertEqual(verified, [leaf.secCertificate, root.secCertificate].map { SecCertificateCopyData($0) as Data })
        XCTAssertNil(subject.verifiedChain(for: page, host: "other.example", anchor: root.secCertificate))
        XCTAssertNil(subject.verifiedChain(for: page, host: host, anchor: foreign.secCertificate))
        let disabled = MinistryCertificateTrust(preference: false, personalBuild: true)
        XCTAssertNil(disabled.verifiedChain(for: page, host: host, anchor: root.secCertificate))
    }

    func testCredentialMissingAnchorAndFutureLeafFailClosed() async throws {
        let root = try await makeRoot()
        let valid = try await makeTLSTrust(signedBy: root)
        XCTAssertNil(subject.credential(for: valid, anchor: nil))

        let future = verificationDate.addingTimeInterval(3600)...verificationDate.addingTimeInterval(7200)
        let notYetValid = try await makeTLSTrust(signedBy: root, validity: future)
        XCTAssertNil(subject.credential(for: notYetValid, anchor: root.secCertificate))
    }

    func testBundledRootDetailsMatchTheApprovedCertificate() throws {
        let details = try XCTUnwrap(MinistryCertificateTrust.rootDetails)
        XCTAssertEqual(details.name, "Russian Trusted Root CA")
        XCTAssertEqual(details.expiry, ISO8601DateFormatter().date(from: "2032-02-27T21:04:15Z"))
        XCTAssertEqual(details.fingerprint,
                       "D2:6D:2D:02:31:B7:C3:9F:92:CC:73:85:12:BA:54:10:35:19:E4:40:5D:68:B5:BD:70:3E:97:88:CA:8E:CF:31")
    }

    private func makeRoot() async throws -> CertificateTestFactory.GeneratedCertificate {
        let validity = verificationDate.addingTimeInterval(-86_400)...verificationDate.addingTimeInterval(86_400)
        return try await CertificateTestFactory.makeSelfSigned(commonName: "Test Root", validity: validity)
    }

    private func makeTLSTrust(
        signedBy root: CertificateTestFactory.GeneratedCertificate,
        requestedHost: String? = nil,
        validity: ClosedRange<Date>? = nil
    ) async throws -> SecTrust {
        let currentValidity = verificationDate.addingTimeInterval(-3_600)...verificationDate.addingTimeInterval(3_600)
        let leaf = try await CertificateTestFactory.makeLeaf(
            commonName: host,
            signedBy: root,
            dnsName: host,
            validity: validity ?? currentValidity
        )
        let trust = try CertificateTestFactory.makeTrust(
            from: [leaf.secCertificate, root.secCertificate],
            policy: SecPolicyCreateSSL(true, (requestedHost ?? host) as CFString)
        )
        XCTAssertEqual(SecTrustSetVerifyDate(trust, verificationDate as CFDate), errSecSuccess)
        XCTAssertEqual(SecTrustSetNetworkFetchAllowed(trust, false), errSecSuccess)
        return trust
    }
}
