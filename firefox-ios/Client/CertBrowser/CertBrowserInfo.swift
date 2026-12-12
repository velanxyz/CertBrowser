// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Shared
import SwiftUI

struct CertBrowserInfo: View {
    var onContinue: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if onContinue != nil {
                        Image(systemName: "globe.europe.africa.fill")
                            .font(.system(size: 48))
                            .foregroundStyle(.indigo)
                            .accessibilityHidden(true)
                        Text("CertBrowser")
                            .font(.largeTitle.bold())
                            .accessibilityAddTraits(.isHeader)
                    }

                    section("checkmark.seal", String.AddressToolbar.MinistryCertificate, String.CertBrowserTrust)
                    if onContinue == nil, let root = MinistryCertificateTrust.rootDetails {
                        rootDetails(root)
                    }
                    section("key", String.CertBrowserLocalTitle, String.CertBrowserLocal)
                    section("network", String.CertBrowserNetworkTitle, String.CertBrowserNetwork)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
            }

            if let onContinue {
                Button(action: onContinue) {
                    Text(String.CertBrowserContinue)
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.borderedProminent)
                .tint(.indigo)
                .padding(24)
                .accessibilityIdentifier("CertBrowser.Continue")
            }
        }
        .frame(maxWidth: 580)
    }

    private func rootDetails(_ root: MinistryCertificateTrust.RootDetails) -> some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: .AddressToolbar.MinistryCertificateValidUntil)
                    .foregroundStyle(.secondary)
                Text(root.expiry, format: .dateTime.day().month(.wide).year().hour().minute())
                Text(verbatim: "SHA-256")
                    .foregroundStyle(.secondary)
                Text(verbatim: root.fingerprint)
                    .font(.system(.footnote, design: .monospaced))
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("CertBrowser.RootFingerprint")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
        } label: {
            Text(verbatim: root.name)
                .font(.headline)
        }
    }

    private func section(_ symbol: String, _ title: String, _ details: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(details)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
