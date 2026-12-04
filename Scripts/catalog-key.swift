//
//  catalog-key.swift
//  QueueSync › Scripts
//
//  PURPOSE
//  The signing key for the fetchable player catalog (#50,
//  docs/PLAYERS.md §16.3). The private key lives only in your login
//  Keychain (a generic password, service
//  `com.emediadesigns.QueueSync.catalog-signing`), with a backup copy in
//  1Password: never in either repo. The app holds the public key
//  (`CatalogSignature.publicKeys`) and uses a downloaded catalog only if
//  its signature verifies.
//
//  USAGE (from the repository root)
//      swift Scripts/catalog-key.swift new
//          Makes a key pair, saves the private key in the Keychain and
//          prints the public key to paste into CatalogSignature.swift.
//          Refuses if a key is already saved.
//      swift Scripts/catalog-key.swift public
//          Prints the saved key's public key again.
//      swift Scripts/catalog-key.swift sign <catalog.json>
//          Prints the base64 signature of the file's exact bytes (what
//          catalog.json.sig holds). Used by Scripts/publish-catalog.sh.
//      swift Scripts/catalog-key.swift verify <catalog.json> <catalog.json.sig> [public key]
//          Checks a signature, by default with the saved key's public key.
//
//  BACKUP
//  After `new`, copy the private key into 1Password without it appearing
//  on screen:
//      security find-generic-password -s com.emediadesigns.QueueSync.catalog-signing -a catalog-signing-key -w | pbcopy
//  then paste it into a new 1Password item and clear the clipboard. To
//  restore on another Mac:
//      security add-generic-password -s com.emediadesigns.QueueSync.catalog-signing -a catalog-signing-key -w '<pasted key>'
//
//  The Keychain may ask you to allow access the first time `sign` or
//  `public` reads the key: choose Allow (or Always Allow).
//

import CryptoKit
import Foundation
import Security

let service = "com.emediadesigns.QueueSync.catalog-signing"
let account = "catalog-signing-key"

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

/// The saved private key, or `nil` if there is none.
func savedKey() -> Curve25519.Signing.PrivateKey? {
    let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: service,
        kSecAttrAccount as String: account,
        kSecReturnData as String: true,
        kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    if status == errSecItemNotFound { return nil }
    guard status == errSecSuccess, let data = item as? Data,
          let text = String(data: data, encoding: .utf8),
          let raw = Data(base64Encoded: text.trimmingCharacters(in: .whitespacesAndNewlines)),
          let key = try? Curve25519.Signing.PrivateKey(rawRepresentation: raw) else {
        fail("Couldn't read the signing key from the Keychain (status \(status)).")
    }
    return key
}

func requireKey() -> Curve25519.Signing.PrivateKey {
    guard let key = savedKey() else {
        fail("No signing key in the Keychain. Make one with: swift Scripts/catalog-key.swift new")
    }
    return key
}

func read(_ path: String) -> Data {
    guard let data = FileManager.default.contents(atPath: path) else { fail("Couldn't read \(path).") }
    return data
}

let arguments = Array(CommandLine.arguments.dropFirst())
switch arguments.first {
case "new":
    if savedKey() != nil {
        fail("A signing key is already in the Keychain. Print its public key with: swift Scripts/catalog-key.swift public")
    }
    let key = Curve25519.Signing.PrivateKey()
    let add: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: service,
        kSecAttrAccount as String: account,
        kSecAttrLabel as String: "QueueSync catalog signing key",
        kSecValueData as String: Data(key.rawRepresentation.base64EncodedString().utf8),
    ]
    let status = SecItemAdd(add as CFDictionary, nil)
    guard status == errSecSuccess else { fail("Couldn't save the key in the Keychain (status \(status)).") }
    print("Saved the private key in your login Keychain (\(service)).")
    print("")
    print("Public key (paste into CatalogSignature.publicKeys):")
    print(key.publicKey.rawRepresentation.base64EncodedString())
    print("")
    print("Now back it up in 1Password:")
    print("  security find-generic-password -s \(service) -a \(account) -w | pbcopy")
    print("then paste into a new 1Password item, and copy something else to clear the clipboard.")

case "public":
    print(requireKey().publicKey.rawRepresentation.base64EncodedString())

case "sign":
    guard arguments.count == 2 else { fail("Usage: swift Scripts/catalog-key.swift sign <catalog.json>") }
    let signature = try requireKey().signature(for: read(arguments[1]))
    print(signature.base64EncodedString())

case "verify":
    guard (3...4).contains(arguments.count) else {
        fail("Usage: swift Scripts/catalog-key.swift verify <catalog.json> <catalog.json.sig> [public key]")
    }
    let publicKey: Curve25519.Signing.PublicKey
    if arguments.count == 4 {
        guard let raw = Data(base64Encoded: arguments[3]),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: raw) else { fail("That public key can't be read.") }
        publicKey = key
    } else {
        publicKey = requireKey().publicKey
    }
    let text = String(decoding: read(arguments[2]), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    guard let signature = Data(base64Encoded: text),
          publicKey.isValidSignature(signature, for: read(arguments[1])) else { fail("The signature doesn't verify.") }
    print("The signature verifies.")

default:
    fail("Usage: swift Scripts/catalog-key.swift new | public | sign <file> | verify <file> <sig> [public key]")
}
