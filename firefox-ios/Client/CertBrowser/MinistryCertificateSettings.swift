// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Shared
import UIKit

final class MinistryCertificateSetting: Setting {
    private let windowUUID: WindowUUID
    private let prefs: Prefs
    private let active: Bool

    init(windowUUID: WindowUUID, prefs: Prefs, active: Bool) {
        self.windowUUID = windowUUID
        self.prefs = prefs
        self.active = active
        super.init(title: NSAttributedString(string: .CertBrowserCertificates))
    }

    override var accessibilityIdentifier: String? { "CertBrowser.Certificates" }
    override var style: UITableViewCell.CellStyle { .value1 }
    override var accessoryView: UIImageView? {
        guard let theme else { return nil }
        return SettingDisclosureUtility.buildDisclosureIndicator(theme: theme)
    }

    override var status: NSAttributedString? {
        let value: String = active ? .Settings.Homepage.Shortcuts.ToggleOn : .Settings.Homepage.Shortcuts.ToggleOff
        return NSAttributedString(string: value)
    }

    override func onClick(_ navigationController: UINavigationController?) {
        let controller = MinistryCertificateSettings(windowUUID: windowUUID, prefs: prefs, active: active)
        navigationController?.pushViewController(controller, animated: true)
    }
}

final class MinistryCertificateSettings: SettingsTableViewController {
    private let prefs: Prefs
    private let active: Bool

    init(windowUUID: WindowUUID, prefs: Prefs, active: Bool) {
        self.prefs = prefs
        self.active = active
        super.init(windowUUID: windowUUID)
        title = .CertBrowserCertificates
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func generateSettings() -> [SettingSection] {
        let toggle = BoolSetting(
            prefs: prefs,
            theme: currentTheme(),
            prefKey: MinistryCertificateTrust.preferenceKey,
            defaultValue: MinistryCertificateTrust.defaultEnabled,
            titleText: .Settings.Browsing.TrustMinistryCertificates
        ) { [weak self] value in
            self?.updateFooter(value)
        }
        let selected = prefs.boolForKey(MinistryCertificateTrust.preferenceKey) ?? MinistryCertificateTrust.defaultEnabled
        var sections = [SettingSection(footerTitle: footer(selected), children: [toggle])]
        if let root = MinistryCertificateTrust.rootDetails {
            sections.append(SettingSection(
                title: NSAttributedString(string: .CertBrowserRootTitle),
                children: [CertBrowserRootSetting(root: root)]
            ))
        }
        return sections
    }

    private func footer(_ selected: Bool) -> NSAttributedString {
        let text = selected == active ? String.Settings.Browsing.TrustMinistryCertificatesDescription
            : String.CertBrowserRestart
        return NSAttributedString(string: text)
    }

    private func updateFooter(_ selected: Bool) {
        let message = footer(selected)
        settings[0] = SettingSection(footerTitle: message, children: settings[0].children)
        let view = tableView.footerView(forSection: 0) as? ThemedTableSectionHeaderFooterView
        view?.titleLabel.text = message.string
        tableView.performBatchUpdates(nil)
        UIAccessibility.post(notification: .announcement, argument: message.string)
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard section != 0 else { return nil }
        return super.tableView(tableView, viewForHeaderInSection: section)
    }
}

private final class CertBrowserRootSetting: Setting {
    private let expiry: Date

    init(root: MinistryCertificateTrust.RootDetails) {
        expiry = root.expiry
        super.init(title: NSAttributedString(string: root.name), enabled: false)
    }

    override var accessibilityIdentifier: String? { "CertBrowser.Root" }

    override var status: NSAttributedString? {
        let date = expiry.formatted(date: .long, time: .omitted)
        return NSAttributedString(string: String(format: .CertBrowserExpiry, date))
    }

    override func onConfigureCell(_ cell: UITableViewCell, theme: Theme) {
        super.onConfigureCell(cell, theme: theme)
        cell.accessibilityTraits = .staticText
        cell.detailTextLabel?.textColor = theme.colors.textSecondary
    }
}
