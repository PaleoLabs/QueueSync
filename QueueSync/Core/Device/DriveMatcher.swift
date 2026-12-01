//
//  DriveMatcher.swift
//  QueueSync › Core › Device
//
//  PURPOSE
//  For a player with more than one drive (built-in memory and a card,
//  docs/PLAYERS.md §7.1), tells which of its drives a newly connected
//  volume is, or that the setup sheet must ask "Which drive is this?".
//  Also tells which mounted volumes come from the same player
//  (`DriveSiblings`), so both drives can be set up together.
//
//  HOW IT FITS
//      DriveIdentityReader (App) ──DriveIdentity──▶ DriveSiblings
//      DeviceMonitor.driveChoice ──DriveMatcher.Input──▶ DriveMatcher
//                                                       │
//                                                       ▼
//                                     DriveChoice (sure, or ask) ──▶ NewDeviceSheet
//  The answer is only a starting point: the user confirms the drive once
//  at setup, and it's saved on the card (`KnownDevice.driveID`).
//

import Foundation

// MARK: - Siblings

/// Tells whether two mounted drives come from the same USB device: a
/// player's built-in memory and its card show up as two disks on one USB
/// device.
enum DriveSiblings {

    /// `true` if `a` and `b` hang off the same USB device: both report the
    /// same USB location ID and, when both report a serial number, the
    /// same one. A drive without a location ID (the Mac's SD slot, say) has
    /// no siblings.
    static func areSiblings(_ a: DriveIdentity, _ b: DriveIdentity) -> Bool {
        guard let location = a.usbLocationID, location == b.usbLocationID else { return false }
        if let serialA = clean(a.usbSerialNumber), let serialB = clean(b.usbSerialNumber) {
            return serialA == serialB
        }
        return true
    }

    /// The volumes that are siblings of one volume, in a stable order.
    ///
    /// - Parameters:
    ///   - uuid: The volume's UUID.
    ///   - identities: Each mounted volume's identity, by volume UUID.
    /// - Returns: The siblings' volume UUIDs (never `uuid` itself), sorted.
    static func siblings(of uuid: String, in identities: [String: DriveIdentity]) -> [String] {
        guard let own = identities[uuid] else { return [] }
        return identities
            .filter { $0.key != uuid && areSiblings(own, $0.value) }
            .map(\.key)
            .sorted()
    }

    /// A serial number with spaces trimmed, or `nil` if there's none.
    private static func clean(_ serial: String?) -> String? {
        guard let trimmed = serial?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }
}

// MARK: - Which drive

/// Which drive a volume is, as far as QueueSync can tell.
enum DriveChoice: Equatable, Sendable {
    /// QueueSync is sure. The sheet shows it as a line, not a question.
    case sure(DriveID, because: DriveChoiceReason)
    /// The sheet asks "Which drive is this?", with `suggested` picked.
    case ask(suggested: DriveID)

    /// The drive picked: the sure one, or the suggestion.
    var driveID: DriveID {
        switch self {
        case .sure(let id, _): return id
        case .ask(let id): return id
        }
    }

    /// `true` if the sheet must ask.
    var asks: Bool {
        if case .ask = self { return true }
        return false
    }
}

/// Why `DriveMatcher` is sure.
enum DriveChoiceReason: Equatable, Sendable {
    /// The player has only one drive.
    case onlyDrive
    /// The volume is in a card reader, so it's the Card.
    case cardReader
    /// The player's other drive is already set up from a sibling volume.
    case otherDriveSetUp
    /// The definition's recognition hints (volume name, disk model, size)
    /// fit this drive only.
    case hints
}

/// Decides which of a player's drives a volume is (docs/PLAYERS.md §7.1
/// "Telling the drives apart").
enum DriveMatcher {

    /// What's known about the volume being set up.
    struct Input: Equatable, Sendable {
        /// How the volume is connected.
        var connection: CardConnection
        /// The volume's name, e.g. "WALKMAN".
        var volumeName: String
        /// The disk's model as reported over USB, if any.
        var diskModel: String?
        /// The whole disk's size in bytes, if known.
        var diskBytes: Int64?
        /// Drives of this player already set up from sibling volumes (the
        /// same USB device), e.g. `["internal"]`.
        var siblingDrives: Set<DriveID> = []
    }

    /// Which drive a volume is.
    ///
    /// The rules, in order:
    /// 1. A player with one drive: that drive.
    /// 2. In a card reader: the Card, but only for a player QueueSync can
    ///    recognise over USB (one with USB signatures). A player without
    ///    signatures, plugged in by cable, also looks like a card reader.
    /// 3. A drive already set up from a sibling volume is left out; if one
    ///    drive is left, it's that one.
    /// 4. Recognition hints: the one drive whose hints all fit, or, when
    ///    none fits, the one drive whose hints didn't rule it out.
    /// 5. Otherwise ask, suggesting the drive the hints left (or the Card).
    ///
    /// - Parameters:
    ///   - player: The player the user picked.
    ///   - input: What's known about the volume.
    /// - Returns: The drive, or a question with a suggestion.
    static func choose(for player: PlayerDefinition, _ input: Input) -> DriveChoice {
        let drives = player.storage.effectiveDrives
        if drives.count == 1 { return .sure(drives[0].id, because: .onlyDrive) }

        let open = drives.filter { !input.siblingDrives.contains($0.id) }
        // Every drive taken (a stale record, say): ask among them all.
        let candidates = open.isEmpty ? drives : open

        if input.connection == .otherDrive, !player.recognition.usbSignatures.isEmpty {
            let cards = candidates.filter { $0.role == .card }
            if cards.count == 1 { return .sure(cards[0].id, because: .cardReader) }
            // Built-in memory can't be in a card reader, so never decide
            // on anything else here.
            let anyCard = cards.first ?? drives.first { $0.role == .card }
            if let anyCard { return .ask(suggested: anyCard.id) }
        }

        if open.count == 1 { return .sure(open[0].id, because: .otherDriveSetUp) }

        let fits = candidates.map { ($0, hintsFit($0.recognition, input)) }
        let matching = fits.filter { $0.1 == true }.map(\.0)
        if matching.count == 1 { return .sure(matching[0].id, because: .hints) }
        let notRuledOut = fits.filter { $0.1 != false }.map(\.0)
        if matching.isEmpty, notRuledOut.count == 1, notRuledOut.count < candidates.count {
            return .sure(notRuledOut[0].id, because: .hints)
        }

        let pool = matching.isEmpty ? (notRuledOut.isEmpty ? candidates : notRuledOut) : matching
        let suggested = pool.first { $0.role == .card } ?? pool[0]
        return .ask(suggested: suggested.id)
    }

    /// Whether a drive's hints fit the volume: `true` if it gives hints and
    /// all fit, `false` if one doesn't, `nil` if it gives none (or none
    /// that can be checked).
    static func hintsFit(_ hints: DriveRecognition, _ input: Input) -> Bool? {
        var checked = false
        if !hints.volumeNames.isEmpty {
            checked = true
            guard hints.volumeNames.contains(where: { same($0, input.volumeName) }) else { return false }
        }
        if !hints.diskModels.isEmpty, let model = input.diskModel {
            checked = true
            guard hints.diskModels.contains(where: { same($0, model) }) else { return false }
        }
        if hints.minimumBytes != nil || hints.maximumBytes != nil, let bytes = input.diskBytes {
            checked = true
            if let minimum = hints.minimumBytes, bytes < minimum { return false }
            if let maximum = hints.maximumBytes, bytes > maximum { return false }
        }
        return checked ? true : nil
    }

    /// Text compares ignoring case and spaces at either end.
    private static func same(_ a: String, _ b: String) -> Bool {
        a.trimmingCharacters(in: .whitespacesAndNewlines)
            .caseInsensitiveCompare(b.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
    }
}

// MARK: - Setting up drives together

extension DriveMatcher {

    /// Which drive each of several sibling volumes is, set up together in
    /// one sheet (docs/PLAYERS.md §7.1 "Setting up").
    ///
    /// Each volume is matched as `choose(for:_:)` does; then a drive one
    /// volume is sure of is taken for the others, so with two drives, one
    /// sure answer settles both. Two volumes sure of the same drive are
    /// both asked instead, so the user picks.
    ///
    /// - Parameters:
    ///   - player: The player the user picked.
    ///   - inputs: What's known about each volume, in the sheet's order.
    /// - Returns: One choice per input, in the same order.
    static func chooseTogether(for player: PlayerDefinition, _ inputs: [Input]) -> [DriveChoice] {
        var inputs = inputs
        var choices = inputs.map { choose(for: player, $0) }
        guard player.storage.effectiveDrives.count > 1 else { return choices }
        // Each round can settle one more volume, so this many rounds is enough.
        for _ in inputs.indices {
            var changed = false
            for index in inputs.indices where choices[index].asks {
                let taken = Set(choices.indices.filter { $0 != index && !choices[$0].asks }.map { choices[$0].driveID })
                guard !taken.isSubset(of: inputs[index].siblingDrives) else { continue }
                inputs[index].siblingDrives.formUnion(taken)
                choices[index] = choose(for: player, inputs[index])
                changed = true
            }
            if !changed { break }
        }
        // Two sure of the same drive: ask both.
        let sure = choices.filter { !$0.asks }.map(\.driveID)
        return choices.map { choice in
            guard !choice.asks, sure.filter({ $0 == choice.driveID }).count > 1 else { return choice }
            return .ask(suggested: choice.driveID)
        }
    }
}

/// A new drive's siblings, for the setup sheet (docs/PLAYERS.md §7.1
/// "Setting up"): the ones to set up with it, or the one already set up
/// that makes it a known player's other drive.
struct DriveSetUpGroup: Equatable, Sendable {

    /// Siblings not set up yet (not saved, not ignored), by volume UUID,
    /// sorted: the sheet sets them up together with the new drive.
    var newSiblings: [String] = []

    /// A sibling already set up for a player with more than one drive.
    /// The new drive is then that player's other drive: the sheet takes the
    /// player and firmware from it and asks only which drive.
    var setUpSibling: KnownDevice?

    /// The group for one new drive.
    ///
    /// - Parameters:
    ///   - uuid: The new drive's volume UUID.
    ///   - identities: What each mounted drive reports, by volume UUID.
    ///   - notSetUp: Mounted drives neither saved nor ignored, by UUID.
    ///   - known: The saved cards.
    ///   - catalog: The players QueueSync knows.
    static func make(for uuid: String, identities: [String: DriveIdentity], notSetUp: Set<String>,
                     known: [KnownDevice], catalog: PlayerCatalog) -> DriveSetUpGroup {
        let siblings = DriveSiblings.siblings(of: uuid, in: identities)
        let setUp = siblings.lazy
            .compactMap { sibling in known.first { $0.volumeUUID == sibling } }
            .first { catalog.definition($0.playerID)?.storage.hasManyDrives == true }
        return DriveSetUpGroup(newSiblings: siblings.filter(notSetUp.contains), setUpSibling: setUp)
    }
}
