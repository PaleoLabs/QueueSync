//
//  CatalogSignature.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  Checks that a downloaded player catalog is one the maintainer published
//  (the fetchable catalog, #50, docs/PLAYERS.md §16.3): `catalog.json.sig`
//  is the base64 Ed25519 signature of `catalog.json`'s exact bytes, made
//  with the private key in the maintainer's login Keychain
//  (`Scripts/catalog-key.swift`). Integrity, not secrecy: the catalog
//  itself is plain JSON anyone can read.
//
//  THE KEYS
//  Two slots, the current key and the next, so the key can be changed
//  without a gap: publish a release with the new key in the second slot,
//  then sign with it, then drop the old one in a later release. A slot
//  holds the base64 raw public key `catalog-key.swift` prints. With no
//  key, nothing verifies, so no download is ever used.
//
//  HOW IT FITS
//  The catalog download (#50 step 4) verifies before it decodes, and hands
//  only a verified catalog to `ActivePlayerCatalog.apply(downloaded:)`.
//

import CryptoKit
import Foundation

/// Verifies downloaded catalogs' signatures.
enum CatalogSignature {

    /// The public keys a published catalog may be signed with: base64 raw
    /// Ed25519 public keys, the current key first (made 2026-12-04 with
    /// `Scripts/catalog-key.swift new`). A second slot holds the next key
    /// while the key changes.
    static let publicKeys: [String] = [
        "QoeO1A0cLtbNGeEpEi8Uh7DvMzwQ8DENharlnN+ZSWU=",
    ]

    /// Why a signature didn't verify.
    enum Failure: Error, Equatable, Sendable {
        /// The app has no usable public key.
        case noKey
        /// The `.sig` file isn't a base64 Ed25519 signature.
        case malformedSignature
        /// The signature doesn't match the catalog under any key.
        case mismatch
    }

    /// Checks `signature` (the `.sig` file's bytes) against `catalog` (the
    /// catalog file's exact bytes).
    ///
    /// - Parameter keys: Base64 raw public keys; by default the app's.
    ///   A key that can't be read is skipped.
    /// - Throws: `Failure` unless some key verifies it.
    static func verify(catalog: Data, signature: Data, keys: [String] = publicKeys) throws(Failure) {
        let publicKeys = keys.compactMap { key -> Curve25519.Signing.PublicKey? in
            guard let raw = Data(base64Encoded: key.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
            return try? Curve25519.Signing.PublicKey(rawRepresentation: raw)
        }
        guard !publicKeys.isEmpty else { throw .noKey }
        guard let text = String(data: signature, encoding: .utf8),
              let raw = Data(base64Encoded: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              raw.count == 64 else { throw .malformedSignature }
        guard publicKeys.contains(where: { $0.isValidSignature(raw, for: catalog) }) else { throw .mismatch }
    }

    /// `true` if `signature` verifies `catalog` under one of `keys`.
    static func isValid(catalog: Data, signature: Data, keys: [String] = publicKeys) -> Bool {
        (try? verify(catalog: catalog, signature: signature, keys: keys)) != nil
    }
}
