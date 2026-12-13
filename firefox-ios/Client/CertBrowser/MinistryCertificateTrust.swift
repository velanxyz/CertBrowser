// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import Common
import Security
import CryptoKit
import UIKit

struct MinistryCertificateTrust: Sendable {
    // SecTrustCopyCertificateChain is thread-safe. Page trust is read here and evaluated on a new trust object.
    struct PageTrust: @unchecked Sendable {
        let value: SecTrust
    }

    static let preferenceKey = "trustMinistryCertificates"
    static let defaultEnabled = true

    let isEnabled: Bool

    init(preference: Bool?, personalBuild: Bool = AppInfo.isPersonalBuild) {
        isEnabled = personalBuild && (preference ?? Self.defaultEnabled)
    }

    // https://gu-st.ru/content/lending/russian_trusted_root_ca_pem.crt
    private static let root: SecCertificate? = {
        guard let url = Bundle.main.url(forResource: "RussianTrustedRootCA", withExtension: "der"),
              let data = try? Data(contentsOf: url) else { return nil }
        return SecCertificateCreateWithData(nil, data as CFData)
    }()

    struct RootDetails: Sendable {
        let name: String
        let expiry: Date
        let fingerprint: String
    }

    static let rootDetails: RootDetails? = {
        guard let root, let name = SecCertificateCopySubjectSummary(root) as String? else { return nil }
        let data = SecCertificateCopyData(root) as Data
        guard let certificate = try? DefaultCertificateDecoder().decodeCertificate(from: data) else { return nil }
        let hash = SHA256.hash(data: data).map { String(format: "%02X", $0) }.joined(separator: ":")
        return RootDetails(name: name, expiry: certificate.notValidAfter, fingerprint: hash)
    }()

    func credential(for trust: SecTrust, anchor: SecCertificate? = Self.root) -> URLCredential? {
        guard isEnabled, let anchor else { return nil }
        var failure: CFError?
        guard !SecTrustEvaluateWithError(trust, &failure),
              let failure,
              CFErrorGetDomain(failure) == kCFErrorDomainOSStatus,
              [Int(errSecNotTrusted), Int(errSecCreateChainFailed)].contains(CFErrorGetCode(failure)) else { return nil }

        // Keep the TLS policies supplied for this connection.
        guard setAnchor(anchor, on: trust) else { return nil }
        if SecTrustEvaluateWithError(trust, nil) {
            return URLCredential(trust: trust)
        }
        SecTrustSetAnchorCertificates(trust, nil)
        SecTrustSetAnchorCertificatesOnly(trust, false)
        return nil
    }

    func verifiedChain(for trust: PageTrust, host: String, anchor: SecCertificate? = Self.root) -> [Data]? {
        guard isEnabled, let anchor else { return nil }
        guard let certificates = SecTrustCopyCertificateChain(trust.value) as? [SecCertificate],
              !certificates.isEmpty else { return nil }
        var evaluation: SecTrust?
        let policy = SecPolicyCreateSSL(true, host as CFString)
        guard SecTrustCreateWithCertificates(certificates as CFArray, policy, &evaluation) == errSecSuccess,
              let evaluation, setAnchor(anchor, on: evaluation),
              SecTrustSetNetworkFetchAllowed(evaluation, false) == errSecSuccess,
              SecTrustEvaluateWithError(evaluation, nil),
              let chain = SecTrustCopyCertificateChain(evaluation) as? [SecCertificate],
              !chain.isEmpty else { return nil }
        return chain.map { SecCertificateCopyData($0) as Data }
    }

    private func setAnchor(_ anchor: SecCertificate, on trust: SecTrust) -> Bool {
        guard SecTrustSetAnchorCertificates(trust, [anchor] as CFArray) == errSecSuccess else { return false }
        guard SecTrustSetAnchorCertificatesOnly(trust, true) == errSecSuccess else {
            SecTrustSetAnchorCertificates(trust, nil)
            return false
        }
        return true
    }
}

extension MinistryCertificateTrust {
    private static let isolatedDocuments = URLSession(configuration: .default.withVPNProxy())

    static var documentSession: URLSession {
        AppInfo.isPersonalBuild ? isolatedDocuments : .sharedWithVPNProxy
    }

    static func handleDownloadChallenge(
        _ challenge: URLAuthenticationChallenge,
        completion: @escaping @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        let space = challenge.protectionSpace
        guard AppInfo.isPersonalBuild, challenge.previousFailureCount == 0,
              space.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              space.serverTrust != nil else {
            completion(.performDefaultHandling, nil)
            return
        }

        Task.detached(priority: .userInitiated) {
            let policy = await MainActor.run {
                (UIApplication.shared.delegate as? AppDelegate)?.ministryCertificateTrust
            }
            guard let trust = space.serverTrust, let credential = policy?.credential(for: trust) else {
                completion(.performDefaultHandling, nil)
                return
            }
            completion(.useCredential, credential)
        }
    }
}
