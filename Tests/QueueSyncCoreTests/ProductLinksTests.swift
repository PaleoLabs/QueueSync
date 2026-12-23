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
        ProductLinks.reportProblem, ProductLinks.playerReport, ProductLinks.coffee,
    ])
    func fixedAddress(url: URL) {
        #expect(url.scheme == "https")
        #expect(url.query() == nil)
        #expect(url.fragment() == nil)
    }

    /// GitHub's forms show only a sign-in page to anyone without an account,
    /// so both open pages that offer an email too.
    @Test("Reports open the website, not GitHub")
    func reports() {
        #expect(ProductLinks.reportProblem.absoluteString == "https://emediadesigns.com/support")
        #expect(ProductLinks.playerReport.absoluteString
            == "https://emediadesigns.com/queuesync/player-report")
    }
}
