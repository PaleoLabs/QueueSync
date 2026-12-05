//
//  CatalogDownloadTests.swift
//  QueueSyncCoreTests
//
//  Downloading the published player catalog (#50, docs/PLAYERS.md §16.5),
//  with a stubbed loader and a key pair made in the test: a 200 that's
//  saved, a 304, network and HTTP errors, a bad signature, a catalog that
//  isn't newer, the ETag, when a check is due, and the cache left as it
//  was on every failure.
//

import CryptoKit
import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Catalog download")
struct CatalogDownloadTests {

    private let key = Curve25519.Signing.PrivateKey()
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "CatalogDownloadTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    private static let bundled = BuiltInPlayerCatalog.Contents(catalogVersion: 3, players: [BuiltInPlayers.shanlingQ2])

    private var publicKey: String { key.publicKey.rawRepresentation.base64EncodedString() }

    /// Catalog JSON with this version.
    private func catalog(_ version: Int) throws -> Data {
        var q2 = BuiltInPlayers.shanlingQ2
        q2.identity.fullName = "Shanling Q2 v\(version)"
        return try BuiltInPlayerCatalog.encode(.init(catalogVersion: version, players: [q2]))
    }

    private func sig(_ data: Data, with signer: Curve25519.Signing.PrivateKey? = nil) throws -> Data {
        Data(try (signer ?? key).signature(for: data).base64EncodedString().utf8)
    }

    /// A stub server: each URL's answer, and the requests it saw.
    private final class Server: @unchecked Sendable {
        var answers: [URL: Result<(Int, Data, String?), URLError>] = [:]
        var requests: [URLRequest] = []
        private let lock = NSLock()

        func fetch(_ request: URLRequest) throws -> (Data, URLResponse) {
            lock.lock()
            defer { lock.unlock() }
            requests.append(request)
            guard let url = request.url, let answer = answers[url] else { throw URLError(.cannotFindHost) }
            let (status, data, etag) = try answer.get()
            let headers = etag.map { ["ETag": $0] } ?? [:]
            return (data, HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: headers)!)
        }

        func serve(_ catalog: Data, sig: Data, etag: String? = "\"v1\"") {
            answers[CatalogDownloader.catalogURL] = .success((200, catalog, etag))
            answers[CatalogDownloader.signatureURL] = .success((200, sig, nil))
        }
    }

    private func downloader(_ server: Server, keys: [String]? = nil) -> CatalogDownloader {
        CatalogDownloader(folder: folder, bundled: Self.bundled, keys: keys ?? [publicKey],
                          fetch: { try server.fetch($0) })
    }

    // MARK: - A new catalog

    @Test("A newer, signed catalog is saved and returned")
    func updated() async throws {
        let server = Server()
        let data = try catalog(4)
        server.serve(data, sig: try sig(data))
        let downloader = downloader(server)
        let now = Date(timeIntervalSince1970: 1_800_000_000)

        let outcome = await downloader.check(now: now)
        let contents = try BuiltInPlayerCatalog.decode(data)
        #expect(outcome == .updated(contents))
        #expect(downloader.cached() == contents)
        #expect(downloader.state() == .init(etag: "\"v1\"", lastChecked: now, lastUpdated: now))
        #expect(server.requests.first?.value(forHTTPHeaderField: "If-None-Match") == nil)
        #expect(server.requests.first?.value(forHTTPHeaderField: "User-Agent") == "QueueSync")
    }

    @Test("The next check sends the ETag; a 304 keeps the saved copy")
    func notModified() async throws {
        let server = Server()
        let data = try catalog(4)
        server.serve(data, sig: try sig(data))
        let downloader = downloader(server)
        _ = await downloader.check()

        server.answers[CatalogDownloader.catalogURL] = .success((304, Data(), nil))
        server.requests = []
        let later = Date(timeIntervalSince1970: 1_900_000_000)
        #expect(await downloader.check(now: later) == .notModified)
        #expect(server.requests.count == 1)
        #expect(server.requests.first?.value(forHTTPHeaderField: "If-None-Match") == "\"v1\"")
        #expect(downloader.cached() == (try BuiltInPlayerCatalog.decode(data)))
        #expect(downloader.state().lastChecked == later)
        #expect(downloader.state().etag == "\"v1\"")
    }

    @Test("Without a saved copy, no ETag is sent")
    func noETagWithoutCopy() async throws {
        let server = Server()
        server.answers[CatalogDownloader.catalogURL] = .success((500, Data(), nil))
        let downloader = downloader(server)
        _ = await downloader.check()
        #expect(server.requests.first?.value(forHTTPHeaderField: "If-None-Match") == nil)
    }

    // MARK: - Failures keep the last good copy

    /// Saves a good version-4 copy, then runs `change` on the server and
    /// checks again: the result must be a failure that leaves the copy.
    private func failsKeepingCopy(_ change: (Server) throws -> Void) async throws -> CatalogDownloader.Failure? {
        let server = Server()
        let good = try catalog(4)
        server.serve(good, sig: try sig(good))
        let downloader = downloader(server)
        _ = await downloader.check()
        try change(server)
        let outcome = await downloader.check()
        #expect(downloader.cached() == (try BuiltInPlayerCatalog.decode(good)))
        #expect(downloader.state().etag == "\"v1\"")
        guard case .failed(let failure) = outcome else { return nil }
        return failure
    }

    @Test("A network error")
    func networkError() async throws {
        let failure = try await failsKeepingCopy { $0.answers[CatalogDownloader.catalogURL] = .failure(URLError(.notConnectedToInternet)) }
        guard case .network = failure else { Issue.record("got \(String(describing: failure))"); return }
    }

    @Test("An HTTP error, for the catalog or its signature")
    func httpError() async throws {
        #expect(try await failsKeepingCopy { $0.answers[CatalogDownloader.catalogURL] = .success((404, Data(), nil)) }
                == .httpStatus(404))
        #expect(try await failsKeepingCopy { server in
            let data = try catalog(5)
            server.serve(data, sig: Data())
            server.answers[CatalogDownloader.signatureURL] = .success((404, Data(), nil))
        } == .httpStatus(404))
    }

    @Test("A bad signature")
    func badSignature() async throws {
        let other = Curve25519.Signing.PrivateKey()
        #expect(try await failsKeepingCopy { server in
            let data = try catalog(5)
            server.serve(data, sig: try sig(data, with: other), etag: "\"v2\"")
        } == .signature(.mismatch))
        #expect(try await failsKeepingCopy { server in
            server.serve(try catalog(5), sig: Data("garbage".utf8), etag: "\"v2\"")
        } == .signature(.malformedSignature))
    }

    @Test("A signed catalog that isn't newer than the bundled one")
    func notNewer() async throws {
        #expect(try await failsKeepingCopy { server in
            let data = try catalog(3)
            server.serve(data, sig: try sig(data), etag: "\"v2\"")
        } == .notUsable(.downloadNotNewer))
    }

    @Test("A catalog with an entry this app can't read is still saved and used")
    func entryUnreadable() async throws {
        var object = try #require(JSONSerialization.jsonObject(with: catalog(4)) as? [String: Any])
        var players = try #require(object["players"] as? [Any])
        players.append(["id": "maker.future", "firmwares": "from a newer app"])
        object["players"] = players
        let data = try JSONSerialization.data(withJSONObject: object)
        let server = Server()
        server.serve(data, sig: try sig(data))
        let downloader = downloader(server)

        let contents = try BuiltInPlayerCatalog.decodeDownload(data)
        #expect(contents.unreadable == [.init(id: "maker.future", position: 1)])
        #expect(await downloader.check() == .updated(contents))
        #expect(downloader.cached() == contents)
    }

    @Test("A signed file that isn't a catalog")
    func unreadable() async throws {
        #expect(try await failsKeepingCopy { server in
            let data = Data("not json".utf8)
            server.serve(data, sig: try sig(data), etag: "\"v2\"")
        } == .unreadable)
    }

    // MARK: - No key, the cache, and when it's due

    @Test("With no key, nothing is requested and nothing recorded")
    func noKey() async {
        let server = Server()
        let downloader = downloader(server, keys: [])
        #expect(await downloader.check() == .failed(.noKey))
        #expect(server.requests.isEmpty)
        #expect(downloader.state() == .init())
        #expect(downloader.isDue())
    }

    @Test("A saved copy that no longer verifies isn't used")
    func cachedMustVerify() async throws {
        let server = Server()
        let data = try catalog(4)
        server.serve(data, sig: try sig(data))
        _ = await downloader(server).check()
        let otherKey = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation.base64EncodedString()
        #expect(downloader(server, keys: [otherKey]).cached() == nil)
        #expect(downloader(server).cached() != nil)
    }

    @Test("A check is due with none before, or a day after the last")
    func isDue() async throws {
        let server = Server()
        server.answers[CatalogDownloader.catalogURL] = .success((500, Data(), nil))
        let downloader = downloader(server)
        #expect(downloader.isDue())
        let checked = Date(timeIntervalSince1970: 1_800_000_000)
        _ = await downloader.check(now: checked)
        #expect(!downloader.isDue(now: checked.addingTimeInterval(23 * 60 * 60)))
        #expect(downloader.isDue(now: checked.addingTimeInterval(24 * 60 * 60)))
        // A clock set back counts as due.
        #expect(downloader.isDue(now: checked.addingTimeInterval(-60)))
    }
}
