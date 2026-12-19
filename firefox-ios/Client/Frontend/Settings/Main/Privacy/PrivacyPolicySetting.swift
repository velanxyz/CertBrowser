// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Common
import Foundation
import SwiftUI

class PrivacyPolicySetting: Setting {
    private weak var settingsDelegate: PrivacySettingsDelegate?

    override var accessoryView: UIImageView? {
        guard AppInfo.isPersonalBuild, let theme else { return nil }
        return SettingDisclosureUtility.buildDisclosureIndicator(theme: theme)
    }

    override var url: URL? {
        guard !AppInfo.isPersonalBuild else { return nil }
        return URL(string: "https://www.mozilla.org/privacy/firefox/")
    }

    override var accessibilityIdentifier: String? {
        return AccessibilityIdentifiers.Settings.PrivacyPolicy.title
    }

    init(theme: Theme,
         settingsDelegate: PrivacySettingsDelegate?) {
        self.settingsDelegate = settingsDelegate
        super.init(
            title: NSAttributedString(
                string: AppInfo.isPersonalBuild ? .AppSettingsPrivacyTitle : .AppSettingsPrivacyNotice,
                attributes: [NSAttributedString.Key.foregroundColor: theme.colors.textPrimary]
            )
        )
        self.theme = theme
    }

    override func onClick(_ navigationController: UINavigationController?) {
        if AppInfo.isPersonalBuild {
            guard let theme else { return }
            let controller = UIHostingController(rootView: CertBrowserInfo(theme: theme))
            controller.overrideUserInterfaceStyle = theme.type.getInterfaceStyle()
            controller.title = String.AppSettingsPrivacyTitle
            navigationController?.pushViewController(controller, animated: true)
            return
        }
        settingsDelegate?.askedToOpen(url: url, withTitle: title)
    }
}
