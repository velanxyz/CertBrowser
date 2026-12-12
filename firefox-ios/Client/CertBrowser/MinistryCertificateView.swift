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
    @ScaledMetric(relativeTo: .title3) private var sealSize = 44.0

    private var colors: ThemeColourPalette { theme.colors }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 20)
                .padding(.top, 22)
                .padding(.bottom, 18)

            ScrollView {
                details
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                    .frame(maxWidth: 520)
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(colors.layer1).ignoresSafeArea())
        .foregroundColor(Color(colors.textPrimary))
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(ImageIdentifiers.ministryCertificateSeal)
                .resizable()
                .scaledToFit()
                .frame(width: sealSize * 0.55, height: sealSize * 0.55)
                .foregroundColor(Color(colors.textAccent))
                .frame(width: sealSize, height: sealSize)
                .background(Color(colors.textAccent).opacity(0.10), in: Circle())
                .accessibilityHidden(true)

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
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Color(colors.textSecondary))
                    .frame(width: 30, height: 30)
                    .background(Color(colors.layer3), in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: .CloseButtonTitle))
            .accessibilityIdentifier(A11y.close)
            .accessibilityAction(.escape, onClose)
        }
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: .AddressToolbar.MinistryCertificateValidUntil)
                    .font(.subheadline)
                    .foregroundColor(Color(colors.textSecondary))
                Text(leaf.notValidAfter, format: .dateTime.day().month(.wide).year().locale(locale))
                    .font(.body.weight(.semibold))
                    .accessibilityIdentifier(A11y.expiry)
            }

            Rectangle()
                .fill(Color(colors.borderSecondary))
                .frame(height: 1)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: .AddressToolbar.MinistryCertificateChain)
                    .font(.subheadline)
                    .foregroundColor(Color(colors.textSecondary))
                    .accessibilityAddTraits(.isHeader)

                ForEach(chain.indices, id: \.self) { index in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        chainMarker(isRoot: index == chain.indices.last)
                        Text(verbatim: subjectName(of: chain[index]))
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(colors.layer2), in: RoundedRectangle(cornerRadius: 18))
    }

    private func chainMarker(isRoot: Bool) -> some View {
        Group {
            if isRoot {
                Image(ImageIdentifiers.ministryCertificateSeal)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 16, height: 16)
            } else {
                Image(systemName: "circle.fill")
                    .font(.system(size: 5))
            }
        }
        .foregroundColor(Color(colors.textAccent))
        .frame(width: 16)
        .accessibilityHidden(true)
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
