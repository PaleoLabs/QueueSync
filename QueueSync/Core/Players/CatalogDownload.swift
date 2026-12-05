//
//  CatalogDownload.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  Downloads the published player catalog (the fetchable catalog, #50,
//  docs/PLAYERS.md §16.5) and keeps the last good copy:
//    • asks with the saved ETag, so an unchanged catalog costs a 304;
//    • on a new copy, fetches its `.sig`, verifies it (CatalogSignature),
//      decodes it and checks it's newer than the bundled catalog
//      (CatalogSelection); only then saves both files and the ETag;
//    • any failure keeps the last good copy and says why, for the log.
//  At launch, `cached()` reads the saved copy back, verifying it again.
//
//  WHERE
//      Application Support/QueueSync/Catalog/catalog.json
//      Application Support/QueueSync/Catalog/catalog.json.sig
//      Application Support/QueueSync/Catalog/Catalog State.json  (ETag, dates)
//
//  HOW IT FITS
//  `CatalogUpdateModel` (App) decides when to check (at launch if the last
//  check was over a day ago, then daily) and applies what this returns
//  through `ActivePlayerCatalog.apply(downloaded:)`.
//
//  BUILDS
//  Only in builds that set CATALOG_UPDATE: the direct download, not the App
//  Store build (docs/PLAYERS.md §16.10).
//

import Foundation

#if CATALOG_UPDATE

/// Downloads and caches the published player catalog.
struct CatalogDownloader: Sendable {

    /// The published catalog and its signature. `v1` is the schema: a
    /// format older apps can't read is published under `v2/`.
    static let catalogURL = URL(string: "https://queuesync.emediadesigns.com/players/v1/catalog.json")!
    static let signatureURL = URL(string: "https://queuesync.emediadesigns.com/players/v1/catalog.json.sig")!

    /// Time between checks.
    static let checkInterval: TimeInterval = 24 * 60 * 60

    /// Fetches a request: `URLSession.shared` in the app, a stub in tests.
    typealias Fetch = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    /// What's saved besides the two files.
    struct State: Codable, Equatable, Sendable {
        /// The ETag of the saved `catalog.json`.
        var etag: String?
        /// When the last check finished, whatever its outcome.
        var lastChecked: Date?
        /// When the saved copy was downloaded.
        var lastUpdated: Date?
    }

    /// Why a check didn't bring a new catalog.
    enum Failure: Error, Equatable, Sendable {
        /// The app has no public key yet, so nothing could verify: no
        /// request is made.
        case noKey
        /// The network request failed.
        case network(String)
        /// The server answered with this status.
        case httpStatus(Int)
        /// The signature didn't verify.
        case signature(CatalogSignature.Failure)
        /// The catalog couldn't be decoded.
        case unreadable
        /// It decoded, but isn't newer than the bundled catalog or is in
        /// a format this app can't read.
        case notUsable(CatalogSelection.Verdict)
        /// The files couldn't be saved.
        case saving(String)
    }

    /// What a check did.
    enum Outcome: Equatable, Sendable {
        /// The server's copy hasn't changed since the saved one.
        case notModified
        /// A new verified catalog, now saved.
        case updated(BuiltInPlayerCatalog.Contents)
        /// Nothing changed; the last good copy stays.
        case failed(Failure)
    }

    let folder: URL
    let bundled: BuiltInPlayerCatalog.Contents
    let keys: [String]
    let fetch: Fetch

    /// - Parameters:
    ///   - folder: Where the copy is kept; by default
    ///     `Application Support/QueueSync/Catalog`. Tests pass a temp folder.
    ///   - bundled: The catalog the app ships with.
    ///   - keys: The public keys a catalog may be signed with.
    ///   - fetch: Makes requests.
    init(folder: URL = DeviceStore.defaultDirectory.appending(path: "Catalog", directoryHint: .isDirectory),
         bundled: BuiltInPlayerCatalog.Contents = BuiltInPlayers.bundled,
         keys: [String] = CatalogSignature.publicKeys,
         fetch: @escaping Fetch = { try await URLSession.shared.data(for: $0) }) {
        self.folder = folder
        self.bundled = bundled
        self.keys = keys
        self.fetch = fetch
    }

    private var catalogFile: URL { folder.appending(path: "catalog.json") }
    private var signatureFile: URL { folder.appending(path: "catalog.json.sig") }
    private var stateFile: URL { folder.appending(path: "Catalog State.json") }

    // MARK: - Saved state

    /// The saved ETag and dates (empty if none).
    func state() -> State {
        guard let data = try? Data(contentsOf: stateFile),
              let state = try? JSONDecoder.withISODates.decode(State.self, from: data) else { return State() }
        return state
    }

    private func save(_ state: State) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let data = try? JSONEncoder.withISODates.encode(state) {
            try? data.write(to: stateFile, options: .atomic)
        }
    }

    /// `true` if the last check was over a day ago, or there was none.
    func isDue(now: Date = .now) -> Bool {
        guard let last = state().lastChecked else { return true }
        return now.timeIntervalSince(last) >= Self.checkInterval || now < last
    }

    /// The saved copy, if it's there and still verifies and decodes.
    func cached() -> BuiltInPlayerCatalog.Contents? {
        guard let catalog = try? Data(contentsOf: catalogFile),
              let signature = try? Data(contentsOf: signatureFile),
              CatalogSignature.isValid(catalog: catalog, signature: signature, keys: keys) else { return nil }
        return try? BuiltInPlayerCatalog.decodeDownload(catalog)
    }

    // MARK: - Checking

    /// Asks for the published catalog and saves it if it's new, verified
    /// and usable.
    ///
    /// - Parameter now: The time recorded as the check's.
    /// - Returns: What happened. The last check's time is saved whatever
    ///   the outcome, so a failure waits a day like a success.
    /// - Side effects: Up to two HTTPS requests to
    ///   queuesync.emediadesigns.com. Nothing about you is sent, not even
    ///   your app's version; the User-Agent is just "QueueSync".
    func check(now: Date = .now) async -> Outcome {
        var state = state()
        let (outcome, newETag) = await download(etag: cached() == nil ? nil : state.etag)
        // No key: no request was made, so nothing to record.
        if outcome == .failed(.noKey) { return outcome }
        state.lastChecked = now
        if case .updated = outcome {
            state.lastUpdated = now
            state.etag = newETag
        }
        save(state)
        return outcome
    }

    /// The request, verification and saving, without the dates.
    private func download(etag: String?) async -> (result: Outcome, etag: String?) {
        guard !keys.isEmpty else { return (.failed(.noKey), nil) }
        var request = Self.request(Self.catalogURL)
        if let etag { request.setValue(etag, forHTTPHeaderField: "If-None-Match") }

        let catalog: Data
        let newETag: String?
        do {
            let (data, response) = try await fetch(request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 200
            if status == 304 { return (.notModified, nil) }
            guard (200...299).contains(status) else { return (.failed(.httpStatus(status)), nil) }
            catalog = data
            newETag = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "ETag")
        } catch {
            return (.failed(.network(error.localizedDescription)), nil)
        }

        let signature: Data
        do {
            let (data, response) = try await fetch(Self.request(Self.signatureURL))
            let status = (response as? HTTPURLResponse)?.statusCode ?? 200
            guard (200...299).contains(status) else { return (.failed(.httpStatus(status)), nil) }
            signature = data
        } catch {
            return (.failed(.network(error.localizedDescription)), nil)
        }

        do {
            try CatalogSignature.verify(catalog: catalog, signature: signature, keys: keys)
        } catch {
            return (.failed(.signature(error)), nil)
        }
        guard let contents = try? BuiltInPlayerCatalog.decodeDownload(catalog) else { return (.failed(.unreadable), nil) }
        let verdict = CatalogSelection.choose(bundled: bundled, downloaded: contents, appVersion: "").verdict
        guard verdict == .downloadUsed else { return (.failed(.notUsable(verdict)), nil) }

        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            // The signature first: a catalog is only ever read with the
            // signature beside it, and a mismatched pair just fails to verify.
            try signature.write(to: signatureFile, options: .atomic)
            try catalog.write(to: catalogFile, options: .atomic)
        } catch {
            return (.failed(.saving(error.localizedDescription)), nil)
        }
        return (.updated(contents), newETag)
    }

    private static func request(_ url: URL) -> URLRequest {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue("QueueSync", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20
        return request
    }
}

private extension JSONDecoder {
    static var withISODates: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

private extension JSONEncoder {
    static var withISODates: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

#endif
