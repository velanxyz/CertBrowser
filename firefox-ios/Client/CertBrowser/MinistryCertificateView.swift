// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Shared
import SwiftASN1
import SwiftUI
import X509

struct MinistryCertificateView: View {
    typealias A11y = AccessibilityIdentifiers.MinistryCertificateSheet

    let host: String
    let leaf: Certificate
    let chain: [Certificate]
    let theme: Theme
    let onClose: () -> Void

    @Environment(\.locale) private var locale
    @State private var showsChain = false
    let sizing = SheetSizing()

    final class SheetSizing {
        weak var controller: UIViewController?
        var height: CGFloat = 200

        @MainActor
        func update(_ newHeight: CGFloat) {
            guard #available(iOS 16.0, *), newHeight > 0, height != newHeight else { return }
            height = newHeight
            guard let sheet = controller?.sheetPresentationController else { return }
            sheet.animateChanges {
                sheet.detents = [.custom { min(newHeight, $0.maximumDetentValue) }]
            }
        }
    }

    private var colors: ThemeColourPalette { theme.colors }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header.padding(.bottom, 14)
                Divider()
                validity.padding(.vertical, 14)
                Divider()
                certificateChain
            }
            .padding(.horizontal, 22)
            .padding(.top, 22)
            .padding(.bottom, 12)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { sizing.update(ceil(proxy.size.height)) }
                        .onChange(of: proxy.size.height) { height in
                            sizing.update(ceil(height))
                        }
                }
            }
        }
        .background(Color(colors.layer1).ignoresSafeArea())
        .foregroundColor(Color(colors.textPrimary))
        .accessibilityAction(.escape, onClose)
    }

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: .AddressToolbar.MinistryCertificate)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier(A11y.title)
                Text(verbatim: host)
                    .font(.subheadline)
                    .foregroundColor(Color(colors.textSecondary))
                    .accessibilityIdentifier(A11y.host)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onClose) {
                Image(StandardImageIdentifiers.Large.cross)
                    .renderingMode(.template)
                    .foregroundColor(Color(colors.iconSecondary))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: .CloseButtonTitle))
            .accessibilityIdentifier(A11y.close)
        }
    }

    @ViewBuilder private var validity: some View {
        if #available(iOS 16.0, *) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    expiryLabel.fixedSize()
                    Spacer(minLength: 0)
                    expiryDate.fixedSize()
                }
                stackedValidity
            }
        } else {
            stackedValidity
        }
    }

    private var stackedValidity: some View {
        VStack(alignment: .leading, spacing: 4) {
            expiryLabel
            expiryDate
        }
    }

    private var expiryLabel: some View {
        Text(verbatim: .AddressToolbar.MinistryCertificateValidUntil)
            .foregroundColor(Color(colors.textSecondary))
    }

    private var expiryDate: some View {
        Text(leaf.notValidAfter, format: .dateTime.day().month(.wide).year().locale(locale))
            .accessibilityIdentifier(A11y.expiry)
    }

    private var certificateChain: some View {
        DisclosureGroup(isExpanded: $showsChain) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(chain.indices, id: \.self) { index in
                    Text(verbatim: subjectName(of: chain[index]))
                        .font(.subheadline)
                        .foregroundColor(Color(colors.textSecondary))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, CGFloat(min(index, 2)) * 14)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 10)
        } label: {
            Text(verbatim: .AddressToolbar.MinistryCertificateChain)
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .contentShape(Rectangle())
                .accessibilityIdentifier(A11y.chain)
        }
        .tint(Color(colors.iconSecondary))
    }

    private func subjectName(of certificate: Certificate) -> String {
        for relativeName in certificate.subject {
            for attribute in relativeName where attribute.type == .RDNAttributeType.commonName {
                if let name = String(attribute.value), !name.isEmpty {
                    return name
                }
            }
        }
        return certificate.subject.description
    }
}
