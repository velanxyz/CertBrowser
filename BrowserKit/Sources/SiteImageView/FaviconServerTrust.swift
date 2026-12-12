// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Kingfisher
import UIKit

extension DefaultSiteImageHandler {
    public convenience init(faviconCredential: @escaping @Sendable (SecTrust) -> URLCredential?) {
        let trust = FaviconServerTrust(credential: faviconCredential)
        let network = DefaultHTMLDataRequest(delegate: trust)
        let fetcher = DefaultFaviconURLFetcher(network: network)
        self.init(urlHandler: DefaultFaviconURLHandler(urlFetcher: fetcher),
                  imageHandler: DefaultImageHandler(faviconFetcher: trust))
    }
}

extension FaviconImageView {
    public func setFavicon(_ model: FaviconImageViewModel, using handler: SiteImageHandler) {
        imageFetcher = handler
        setFavicon(model)
    }
}

final class FaviconServerTrust: NSObject, URLSessionDelegate, AuthenticationChallengeResponsible, FaviconFetcher {
    private let credential: @Sendable (SecTrust) -> URLCredential?

    init(credential: @escaping @Sendable (SecTrust) -> URLCredential?) {
        self.credential = credential
    }

    func fetchFavicon(from imageURL: URL, imageDownloader: SiteImageDownloader) async throws -> UIImage {
        (imageDownloader as? ImageDownloader)?.authenticationChallengeResponder = self
        return try await DefaultFaviconFetcher().fetchFavicon(from: imageURL, imageDownloader: imageDownloader)
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        response(for: challenge.protectionSpace)
    }

    func downloader(
        _ downloader: ImageDownloader,
        didReceive challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        response(for: challenge.protectionSpace)
    }

    func response(for space: URLProtectionSpace) -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        guard space.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = space.serverTrust, let credential = credential(trust) else {
            return (.performDefaultHandling, nil)
        }
        return (.useCredential, credential)
    }
}
