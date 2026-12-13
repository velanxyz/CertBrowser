// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Shared
import UIKit

struct RootExpiryReminder {
    enum Stage: String {
        case ninetyDays, thirtyDays, expired
    }

    let root: MinistryCertificateTrust.RootDetails
    let prefs: Prefs

    private var dismissalKey: String { "certBrowser.expiry.\(root.fingerprint)" }

    func stage(at now: Date) -> Stage? {
        let remaining = root.expiry.timeIntervalSince(now)
        guard remaining > 0 else { return .expired }
        let day: TimeInterval = 86_400
        guard remaining <= 90 * day else { return nil }
        let stage: Stage = remaining <= 30 * day ? .thirtyDays : .ninetyDays
        return prefs.stringForKey(dismissalKey) == stage.rawValue ? nil : stage
    }

    func dismiss(_ stage: Stage) {
        guard stage != .expired else { return }
        prefs.setString(stage.rawValue, forKey: dismissalKey)
    }
}

final class RootExpiryBanner: UIView {
    private let reminder: RootExpiryReminder
    private var displayedStage: RootExpiryReminder.Stage?
    private lazy var collapsed = heightAnchor.constraint(equalToConstant: 0)

    init(reminder: RootExpiryReminder) {
        self.reminder = reminder
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        collapsed.isActive = true
        for name in [UIApplication.didBecomeActiveNotification, UIApplication.significantTimeChangeNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: name, object: nil)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func install(in parent: UIView) -> NSLayoutYAxisAnchor {
        parent.addSubview(self)
        NSLayoutConstraint.activate([
            topAnchor.constraint(equalTo: parent.topAnchor),
            leadingAnchor.constraint(equalTo: parent.leadingAnchor),
            trailingAnchor.constraint(equalTo: parent.trailingAnchor)
        ])
        return bottomAnchor
    }

    @objc func refresh() {
        show(reminder.stage(at: Date()))
    }

    private func show(_ stage: RootExpiryReminder.Stage?) {
        guard displayedStage != stage else { return }
        displayedStage = stage
        subviews.forEach { $0.removeFromSuperview() }
        collapsed.isActive = stage == nil
        guard let stage else { return }

        let expired = stage == .expired
        backgroundColor = expired ? .systemRed : .systemYellow
        let date = reminder.root.expiry.formatted(date: .abbreviated, time: .omitted)
        let label = UILabel()
        label.text = String(format: expired ? .CertBrowserExpired : .CertBrowserExpiring, date)
        label.font = .preferredFont(forTextStyle: .subheadline)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = .black
        label.numberOfLines = 0
        label.accessibilityIdentifier = "CertBrowser.ExpiryNotice"
        let row = UIStackView(arrangedSubviews: [label])
        row.translatesAutoresizingMaskIntoConstraints = false
        row.alignment = .center
        if !expired {
            row.addArrangedSubview(closeButton(for: stage))
        }
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            row.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -12)
        ])
    }

    private func closeButton(for stage: RootExpiryReminder.Stage) -> UIButton {
        let button = UIButton(type: .system)
        button.tintColor = .black
        button.setImage(UIImage(systemName: "xmark"), for: .normal)
        button.accessibilityLabel = String.CloseButtonTitle
        button.widthAnchor.constraint(equalToConstant: 44).isActive = true
        button.heightAnchor.constraint(equalToConstant: 44).isActive = true
        button.addAction(UIAction { [weak self] _ in
            self?.reminder.dismiss(stage)
            self?.refresh()
        }, for: .touchUpInside)
        return button
    }
}
