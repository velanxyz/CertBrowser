// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import ComponentLibrary
import Shared
import SwiftUI

final class CertBrowserPrivacySetting: Setting {
    init(theme: Theme) {
        super.init(title: NSAttributedString(string: .AppSettingsPrivacyTitle))
        self.theme = theme
    }

    override var accessibilityIdentifier: String? { AccessibilityIdentifiers.Settings.PrivacyPolicy.title }

    override var accessoryView: UIImageView? {
        guard let theme else { return nil }
        return SettingDisclosureUtility.buildDisclosureIndicator(theme: theme)
    }

    override func onClick(_ navigationController: UINavigationController?) {
        guard let theme else { return }
        let controller = UIHostingController(rootView: CertBrowserInfo(theme: theme))
        controller.overrideUserInterfaceStyle = theme.type.getInterfaceStyle()
        controller.title = .AppSettingsPrivacyTitle
        navigationController?.pushViewController(controller, animated: true)
    }
}

struct CertBrowserInfo: View {
    let theme: Theme
    var onContinue: (() -> Void)?
    @State private var showsPrivacy = false

    var body: some View {
        if let onContinue {
            welcome(onContinue: onContinue)
        } else {
            CertBrowserNotice(theme: theme)
        }
    }

    private func welcome(onContinue: @escaping () -> Void) -> some View {
        VStack(spacing: 0) {
            introduction
            Button(String.CertBrowserContinue, action: onContinue)
                .primaryButtonStyle(theme: theme)
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .accessibilityIdentifier("CertBrowser.Continue")
        }
        .frame(maxWidth: 580)
        .frame(maxWidth: .infinity)
        .foregroundColor(theme.colors.textPrimary.color)
        .tint(theme.colors.textAccent.color)
        .background(theme.colors.layer1.color.ignoresSafeArea())
        .sheet(isPresented: $showsPrivacy) {
            NavigationView {
                CertBrowserNotice(theme: theme)
                    .navigationTitle(String.AppSettingsPrivacyTitle)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        Button(String.CloseButtonTitle) { showsPrivacy = false }
                            .accessibilityIdentifier("CertBrowser.CloseNotice")
                    }
            }
            .navigationViewStyle(.stack)
            .tint(theme.colors.textAccent.color)
        }
    }

    private var introduction: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    Image(ImageIdentifiers.homeHeaderLogoBall)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 80, height: 80)
                        .accessibilityHidden(true)
                    Text(verbatim: AppName.shortName.rawValue)
                        .font(FXFontStyles.Bold.largeTitle.scaledSwiftUIFont())
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 12)
                    Text(verbatim: .CertBrowserWelcome)
                        .font(.body)
                        .padding(.top, 4)
                        .foregroundStyle(theme.colors.textSecondary.color)
                    Spacer(minLength: 32)
                    VStack(alignment: .leading, spacing: 24) {
                        row(ImageIdentifiers.ministryCertificateSeal, .CertBrowserCertificates, .CertBrowserWelcomeTrust)
                        row(StandardImageIdentifiers.Large.lock, .CertBrowserLocalTitle, .CertBrowserWelcomeLocal)
                        row(StandardImageIdentifiers.Large.search, .CertBrowserSearchTitle, .CertBrowserWelcomeSearch)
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
            Image(symbol)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .foregroundStyle(theme.colors.textAccent.color)
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(verbatim: title).font(.headline).accessibilityAddTraits(.isHeader)
                Text(verbatim: details)
                    .font(.callout)
                    .foregroundStyle(theme.colors.textSecondary.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct CertBrowserNotice: View {
    let theme: Theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                section(.CertBrowserCertificates, .CertBrowserTrust)
                Divider()
                section(.CertBrowserLocalTitle, .CertBrowserLocal)
                Divider()
                section(.CertBrowserNetworkTitle, .CertBrowserNetwork)
            }
            .padding(24)
            .frame(maxWidth: 580, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .foregroundColor(theme.colors.textPrimary.color)
        .background(theme.colors.layer1.color.ignoresSafeArea())
    }

    private func section(_ title: String, _ details: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: details)
                .font(.callout)
                .foregroundStyle(theme.colors.textSecondary.color)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
