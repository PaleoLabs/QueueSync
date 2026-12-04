//
//  CatalogSignatureTests.swift
//  QueueSyncCoreTests
//
//  Verifying a downloaded catalog's signature (#50, docs/PLAYERS.md
//  §16.3), with key pairs made in the test: a good signature, a tampered
//  byte, the wrong key, the second key slot, and a missing or malformed
//  `.sig`.
//

import CryptoKit
import Foundation
import Testing
@testable import QueueSyncCore

@Suite("Catalog signature")
struct CatalogSignatureTests {

    private let key = Curve25519.Signing.PrivateKey()
    private let otherKey = Curve25519.Signing.PrivateKey()
    private let catalog = Data(#"{ "catalogVersion" : 2, "players" : [], "schemaVersion" : 1 }"#.utf8)

    private func publicKey(_ key: Curve25519.Signing.PrivateKey) -> String {
        key.publicKey.rawRepresentation.base64EncodedString()
    }

    /// The `.sig` file for `data`, as `catalog-key.swift sign` prints it.
    private func sig(_ data: Data, with key: Curve25519.Signing.PrivateKey) throws -> Data {
        Data((try key.signature(for: data).base64EncodedString() + "\n").utf8)
    }

    @Test("A good signature verifies")
    func good() throws {
        let signature = try sig(catalog, with: key)
        try CatalogSignature.verify(catalog: catalog, signature: signature, keys: [publicKey(key)])
        #expect(CatalogSignature.isValid(catalog: catalog, signature: signature, keys: [publicKey(key)]))
    }

    @Test("One changed byte fails")
    func tampered() throws {
        let signature = try sig(catalog, with: key)
        var changed = catalog
        changed[changed.startIndex + 20] ^= 0x01
        #expect(throws: CatalogSignature.Failure.mismatch) {
            try CatalogSignature.verify(catalog: changed, signature: signature, keys: [publicKey(key)])
        }
    }

    @Test("A signature by another key fails")
    func wrongKey() throws {
        let signature = try sig(catalog, with: otherKey)
        #expect(throws: CatalogSignature.Failure.mismatch) {
            try CatalogSignature.verify(catalog: catalog, signature: signature, keys: [publicKey(key)])
        }
    }

    @Test("The second key slot verifies too")
    func secondKey() throws {
        let signature = try sig(catalog, with: otherKey)
        try CatalogSignature.verify(catalog: catalog, signature: signature, keys: [publicKey(key), publicKey(otherKey)])
    }

    @Test("An unreadable key is skipped")
    func unreadableKeySkipped() throws {
        let signature = try sig(catalog, with: key)
        try CatalogSignature.verify(catalog: catalog, signature: signature, keys: ["not a key", publicKey(key)])
    }

    @Test("With no usable key, nothing verifies", arguments: [[String](), ["", "not a key", "AAAA"]])
    func noKey(keys: [String]) throws {
        let signature = try sig(catalog, with: key)
        #expect(throws: CatalogSignature.Failure.noKey) {
            try CatalogSignature.verify(catalog: catalog, signature: signature, keys: keys)
        }
    }

    @Test("A missing or malformed .sig fails",
          arguments: ["", "not base64!", "AAAA", Data(repeating: 7, count: 63).base64EncodedString()])
    func malformed(text: String) {
        #expect(throws: CatalogSignature.Failure.malformedSignature) {
            try CatalogSignature.verify(catalog: catalog, signature: Data(text.utf8), keys: [publicKey(key)])
        }
    }

    @Test("Until the key is made, the app has none: no download is used")
    func appKeys() {
        // When Brian adds the key, this becomes: one or two keys, each a
        // readable Ed25519 public key.
        for key in CatalogSignature.publicKeys {
            let raw = Data(base64Encoded: key)
            #expect(raw.flatMap { try? Curve25519.Signing.PublicKey(rawRepresentation: $0) } != nil, "\(key)")
        }
        #expect(CatalogSignature.publicKeys.count <= 2)
    }
}
