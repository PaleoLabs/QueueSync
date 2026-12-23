//
//  ProductLinksTests.swift
//  QueueSyncCoreTests
//
//  The app's own web links are fixed, secure addresses with nothing added.
//

import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Product links")
struct ProductLinksTests {

    @Test("Every link is https, with no query or fragment", arguments: [
        ProductLinks.website, ProductLinks.releaseNotes, ProductLinks.latestRelease,
        ProductLinks.reportProblem, ProductLinks.coffee,
    ])
    func fixedAddress(url: URL) {
        #expect(url.scheme == "https")
        #expect(url.query() == nil)
        #expect(url.fragment() == nil)
    }

    @Test("Report a Problem opens the page with the issue forms")
    func reportProblem() {
        #expect(ProductLinks.reportProblem.absoluteString
            == "https://github.com/PaleoLabs/QueueSync/issues/new/choose")
    }
}
