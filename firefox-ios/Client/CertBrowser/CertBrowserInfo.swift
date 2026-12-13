// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Shared
import SwiftUI

struct CertBrowserInfo: View {
    var onContinue: (() -> Void)?
    @State private var showsPrivacy = false

    var body: some View {
        if let onContinue {
            welcome(onContinue: onContinue)
        } else {
            CertBrowserNotice()
        }
    }

    private func welcome(onContinue: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            introduction
            Button(action: onContinue) {
                Text(verbatim: .CertBrowserContinue)
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 18)
            .accessibilityIdentifier("CertBrowser.Continue")
        }
        .frame(maxWidth: 580)
        .tint(.indigo)
        .background(
            LinearGradient(
                colors: [.purple.opacity(0.12), .clear, .clear],
                startPoint: .top,
                endPoint: .bottom
            ).ignoresSafeArea()
        )
        .sheet(isPresented: $showsPrivacy) {
            NavigationView {
                CertBrowserNotice()
                    .navigationTitle(String.AppSettingsPrivacyNotice)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        Button(String.CloseButtonTitle) { showsPrivacy = false }
                            .accessibilityIdentifier("CertBrowser.CloseNotice")
                    }
            }
            .navigationViewStyle(.stack)
        }
    }

    private var introduction: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    Image(ImageIdentifiers.homeHeaderLogoBall)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 92, height: 92)
                        .accessibilityHidden(true)
                    Text("CertBrowser")
                        .font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 20)
                    Text(verbatim: .CertBrowserWelcome)
                        .font(.title3)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 32)
                    VStack(alignment: .leading, spacing: 24) {
                        row("checkmark.seal", .AddressToolbar.MinistryCertificate, .CertBrowserWelcomeTrust)
                        row("key", .CertBrowserLocalTitle, .CertBrowserWelcomeLocal)
                        row("magnifyingglass", .CertBrowserSearchTitle, .CertBrowserWelcomeSearch)
                    }
                    Spacer(minLength: 32)
                    Button(String.CertBrowserMore) { showsPrivacy = true }
                        .font(.callout.weight(.medium))
                        .accessibilityIdentifier("CertBrowser.Privacy")
                        .frame(minHeight: 44)
                }
                .padding(.horizontal, 24)
                .padding(.top, 32)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
        }
    }

    private func row(_ symbol: String, _ title: String, _ details: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title2.weight(.medium))
                .foregroundStyle(.indigo)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(verbatim: title).font(.headline).accessibilityAddTraits(.isHeader)
                Text(verbatim: details)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct CertBrowserNotice: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                section("checkmark.seal", .AddressToolbar.MinistryCertificate, .CertBrowserTrust)
                if let root = MinistryCertificateTrust.rootDetails {
                    rootDetails(root)
                }
                section("key", .CertBrowserLocalTitle, .CertBrowserLocal)
                section("network", .CertBrowserNetworkTitle, .CertBrowserNetwork)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
        .frame(maxWidth: 580)
    }

    private func rootDetails(_ root: MinistryCertificateTrust.RootDetails) -> some View {
        DisclosureGroup {
            CertBrowserRootDetails(root: root)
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

private struct CertBrowserRootDetails: View {
    let root: MinistryCertificateTrust.RootDetails

    var body: some View {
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
    }
}

final class CertBrowserRootSetting: Setting {
    private let root: MinistryCertificateTrust.RootDetails

    init(root: MinistryCertificateTrust.RootDetails) {
        self.root = root
        super.init(title: NSAttributedString(string: root.name))
    }

    override var accessibilityIdentifier: String? { "CertBrowser.Root" }
    override var accessoryType: UITableViewCell.AccessoryType { .disclosureIndicator }

    override var status: NSAttributedString? {
        let expiry = root.expiry.formatted(date: .abbreviated, time: .omitted)
        return NSAttributedString(string: String(format: .CertBrowserExpiry, expiry))
    }

    override func onClick(_ navigationController: UINavigationController?) {
        let screen = ScrollView {
            CertBrowserRootDetails(root: root).padding(24)
        }
        let controller = UIHostingController(rootView: screen)
        controller.title = root.name
        navigationController?.pushViewController(controller, animated: true)
    }
}
