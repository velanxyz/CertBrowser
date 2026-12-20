// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import XCTest
import WebKit
@testable import Client

@MainActor
final class DownloadTests: XCTestCase {
    var download: Download!

    override func setUp() async throws {
        try await super.setUp()
        download = Download(originWindow: .XCTestDefaultUUID)
    }

    override func tearDown() async throws {
        download = nil
        try await super.tearDown()
    }

    func testDelegateMemoryLeak() {
        let mockDownloadDelegate = MockDownloadDelegate()
        download.delegate = mockDownloadDelegate
        trackForMemoryLeaks(download, file: #filePath, line: #line)
        download = nil
    }

    func testCancelDoesNotLeak() {
        let mockDownloadDelegate = MockDownloadDelegate()
        download.delegate = mockDownloadDelegate

        // Simulate canceling the download
        download.cancel()

        // Check for memory leaks
        trackForMemoryLeaks(download, file: #filePath, line: #line)

        download = nil
    }

    func testPauseDoesNotLeak() {
        let mockDownloadDelegate = MockDownloadDelegate()
        download.delegate = mockDownloadDelegate

        // Simulate pausing the download
        download.pause()

        // Check for memory leaks
        trackForMemoryLeaks(download, file: #filePath, line: #line)

        download = nil
    }

    func testResumeDoesNotLeak() {
        let mockDownloadDelegate = MockDownloadDelegate()
        download.delegate = mockDownloadDelegate

        // Simulate resuming the download
        download.resume()

        // Check for memory leaks
        trackForMemoryLeaks(download, file: #filePath, line: #line)

        download = nil
    }

    // MARK: - Download path containment

    func testUniqueDownloadPath_plainFilename_isInsideDownloadsDirectory() throws {
        let url = try download.uniqueDownloadPathForFilename("file.pdf")

        XCTAssertEqual(url.lastPathComponent, "file.pdf")
        XCTAssertEqual(url.deletingLastPathComponent().lastPathComponent, "Downloads")
    }

    func testUniqueDownloadPath_traversalFilename_throws() {
        // The filename is normally sanitized at assignment; this guards the write site itself.
        XCTAssertThrowsError(try download.uniqueDownloadPathForFilename("../../escaped.plist")) { error in
            guard case DownloadPathError.unsafeFilename(let name) = error else {
                return XCTFail("Expected DownloadPathError.unsafeFilename, got \(error)")
            }
            XCTAssertEqual(name, "../../escaped.plist")
        }
    }

    func testUniqueDownloadPath_dotDotFilename_throws() {
        XCTAssertThrowsError(try download.uniqueDownloadPathForFilename(".."))
    }

    // MARK: - BlobDownload filename sanitization

    func testBlobDownload_traversalFilename_isSanitized() {
        let subject = BlobDownload(originWindow: .XCTestDefaultUUID,
                                   filename: "../../escaped.plist",
                                   mimeType: "application/pdf",
                                   size: 0,
                                   data: Data())

        XCTAssertEqual(subject.filename, "escaped.plist")
    }

    func testBlobDownload_strippedCharactersFormingTraversal_isSanitized() {
        // stripUnicode removes the zero-width spaces, which would otherwise form "../../" after stripping.
        // Sanitization must therefore run after stripping, not before.
        let subject = BlobDownload(originWindow: .XCTestDefaultUUID,
                                   filename: ".\u{200B}./.\u{200B}./escaped.pdf",
                                   mimeType: "application/pdf",
                                   size: 0,
                                   data: Data())

        XCTAssertEqual(subject.filename, "escaped.pdf")
    }
}

@MainActor
final class HTTPDownloadTests: XCTestCase {
    private let testURL = URL(string: "https://example.com/file.pdf")!

    func testHTTPDownloadPreservesPDFBytesAndDoesNotOverwriteExistingFile() throws {
        let filename = "spisok-gorodov-dostavka-\(UUID().uuidString).pdf"
        let url = testURL.deletingLastPathComponent().appendingPathComponent(filename)
        let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil,
                                                     headerFields: ["Content-Type": "application/pdf"]))
        let download = try XCTUnwrap(HTTPDownload(originWindow: .XCTestDefaultUUID,
                                                  cookieStore: WKWebsiteDataStore.default().httpCookieStore,
                                                  preflightResponse: response,
                                                  request: URLRequest(url: url)))
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 200, height: 100))
        let data = renderer.pdfData { context in
            context.beginPage()
            ("CertBrowser" as NSString).draw(at: .zero, withAttributes: nil)
        }
        let source = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        let existing = try download.uniqueDownloadPathForFilename(filename)
        try FileManager.default.createDirectory(at: existing.deletingLastPathComponent(), withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: source)
            try? FileManager.default.removeItem(at: existing)
        }
        try data.write(to: source)
        let original = Data("previous download".utf8)
        try original.write(to: existing, options: .withoutOverwriting)
        let destination = try download.uniqueDownloadPathForFilename(filename)
        defer { try? FileManager.default.removeItem(at: destination) }
        let task = URLSession.shared.downloadTask(with: url)
        defer { task.cancel() }

        download.urlSession(.shared, downloadTask: task, didFinishDownloadingTo: source)

        XCTAssertTrue(download.isComplete)
        XCTAssertEqual(try Data(contentsOf: existing), original)
        XCTAssertEqual(try Data(contentsOf: destination), data)
        XCTAssertEqual(try XCTUnwrap(CGPDFDocument(destination as CFURL)).numberOfPages, 1)
    }

    func testInit_doesNotCreateSession() throws {
        let download = try createSubject()

        XCTAssertNil(download.session)
        XCTAssertNil(download.task)
    }

    func testInitWithoutResume_releasesDownload() throws {
        weak var weakDownload: HTTPDownload?
        try autoreleasepool {
            let download = try createSubject()
            weakDownload = download
        }

        waitForDeallocation({ weakDownload })
    }

    func testResume_createsSessionLazily() throws {
        let download = try createSubject()
        XCTAssertNil(download.session)

        download.resume()

        let session = try waitForSession(afterResuming: download)
        XCTAssertNotNil(download.task)

        let task = try XCTUnwrap(download.task)
        task.cancel()
        download.urlSession(session, task: task, didCompleteWithError: nil)
    }

    func testCancel_releasesDownload() throws {
        weak var weakDownload: HTTPDownload?
        try autoreleasepool {
            let download = try createSubject()
            weakDownload = download
            download.cancel()
        }

        waitForDeallocation({ weakDownload })
    }

    func testCompletion_releasesDownload() throws {
        weak var weakDownload: HTTPDownload?
        try autoreleasepool {
            let download = try createSubject()
            weakDownload = download
            download.resume()
            // resume() creates the session lazily and asynchronously
            // (after the cookie store round-trip).
            let session = try waitForSession(afterResuming: download)
            let task = try XCTUnwrap(download.task)
            // Cancel the task so the session has no outstanding work,
            // matching a real download whose task already reached a terminal state.
            task.cancel()
            download.urlSession(session, task: task, didCompleteWithError: nil)
        }

        waitForDeallocation({ weakDownload })
    }

    func testInit_traversalSuggestedFilename_isSanitized() throws {
        // Foundation normally flattens separators in suggestedFilename; the mock bypasses that
        // so the download's own sanitization is what is under test here.
        let response = MockURLResponse(filename: "../../escaped.plist", url: testURL)
        let download = try XCTUnwrap(HTTPDownload(originWindow: .XCTestDefaultUUID,
                                                  cookieStore: WKWebsiteDataStore.default().httpCookieStore,
                                                  preflightResponse: response,
                                                  request: URLRequest(url: testURL)))
        defer { download.cancel() }

        XCTAssertEqual(download.filename, "escaped.plist")
    }

    private func createSubject() throws -> HTTPDownload {
        let response = try XCTUnwrap(HTTPURLResponse(url: testURL,
                                                     statusCode: 200,
                                                     httpVersion: nil,
                                                     headerFields: nil))
        // A live request can finish before cancellation and leave a file in the next test's Downloads.
        let request = URLRequest(url: testURL, cachePolicy: .returnCacheDataDontLoad)
        return try XCTUnwrap(HTTPDownload(originWindow: .XCTestDefaultUUID,
                                          cookieStore: WKWebsiteDataStore.default().httpCookieStore,
                                          preflightResponse: response,
                                          request: request))
    }

    private func waitForSession(afterResuming download: HTTPDownload,
                                timeout: TimeInterval = 10,
                                file: StaticString = #filePath,
                                line: UInt = #line) throws -> URLSession {
        let created = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in download.session != nil },
            object: nil
        )
        wait(for: [created], timeout: timeout)
        return try XCTUnwrap(download.session,
                             "resume() should lazily create the session",
                             file: file,
                             line: line)
    }

    /// The session releases its delegate asynchronously on its delegate queue (main),
    /// so poll instead of asserting right away.
    private func waitForDeallocation(_ object: @escaping () -> AnyObject?,
                                     timeout: TimeInterval = 10,
                                     file: StaticString = #filePath,
                                     line: UInt = #line) {
        let released = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in autoreleasepool { object() == nil } },
            object: nil
        )
        wait(for: [released], timeout: timeout)
        XCTAssertNil(object(),
                     "HTTPDownload should deallocate once its session is invalidated",
                     file: file,
                     line: line)
    }
}

// MARK: - DownloadDelegate Methods
class MockDownloadDelegate: DownloadDelegate {
    // Called when the download is complete
    func download(_ download: Download, didCompleteWithError error: Error?) { }

    // Called when a certain amount of bytes have been downloaded
    func download(_ download: Download, didDownloadBytes bytesDownloaded: Int64) { }

    // Called when the download finishes and provides the location of the downloaded file
    func download(_ download: Download, didFinishDownloadingTo location: URL) { }
}
