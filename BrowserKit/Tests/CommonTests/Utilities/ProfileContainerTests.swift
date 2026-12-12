// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import XCTest
@testable import Common

final class ProfileContainerTests: XCTestCase {
    func testNewPersonalProfileUsesApplicationSupport() {
        let files = ProfileFileManager()
        let root = AppInfo.profileContainerURL(groupIdentifier: nil, fileManager: files, personalBuild: true)

        XCTAssertEqual(root, files.support)
    }

    func testPersonalBuildKeepsExistingProfile() {
        let files = ProfileFileManager()
        files.hasLegacyProfile = true
        let root = AppInfo.profileContainerURL(groupIdentifier: nil, fileManager: files, personalBuild: true)

        XCTAssertEqual(root, files.documents)
    }

    func testRegularBuildRequiresConfiguredGroup() {
        XCTAssertNil(AppInfo.profileContainerURL(groupIdentifier: nil, personalBuild: false))
    }
}

private final class ProfileFileManager: FileManager, @unchecked Sendable {
    let documents = URL(fileURLWithPath: "/Documents")
    let support = URL(fileURLWithPath: "/Library/Application Support")
    var hasLegacyProfile = false

    override func urls(for directory: SearchPathDirectory, in domainMask: SearchPathDomainMask) -> [URL] {
        switch directory {
        case .documentDirectory: return [documents]
        case .applicationSupportDirectory: return [support]
        default: return []
        }
    }

    override func fileExists(atPath path: String) -> Bool {
        hasLegacyProfile && path == documents.appendingPathComponent("profile.profile").path
    }
}
