//
//  CapacityBarHold.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Keeps the capacity bar still while a sync copies (#398). The free space
//  goes down as files arrive, but the card's record is read again only at the
//  end, so the bar counted copied files twice: as Other, and still as To add.
//
//  HOW IT FITS
//  `SyncCoordinator` says when copying starts and ends, `DeviceMonitor` when
//  the record has been read, and `DeviceView` draws the bar from `card(for:)`.
//  Only what's known of the card is kept: To add still follows changed
//  choices. For display only: nothing that plans, checks or copies uses it.
//
//  LETTING GO
//  Once the sync has ended, however it did, and a read of the record that
//  began after that is done, even one that failed. At once if the card goes.
//

import Foundation

/// What the capacity bar needs to know about a card.
struct CapacityBarCard: Sendable, Equatable {
    var totalBytes: Int64
    var freeBytes: Int64
    var manifest: SyncManifest?
    /// Recorded files that aren't on the card (`CardPresence`).
    var missing: Set<String> = []
    var record: CapacityEstimate.Record = .known
}

/// The numbers from before the sync, for one card.
struct CapacityBarHold: Sendable {

    private struct Held: Sendable {
        let volumeUUID: String
        var card: CapacityBarCard
        /// The latest read of the record when copying started.
        let readAtStart: Int
        /// The first read that began after the sync ended; `nil` until then.
        var releasingRead: Int?
    }

    private var held: Held?

    /// The card to draw: the one from before the sync while it's held, or
    /// `live`, also for any other card or drive.
    func card(for volumeUUID: String, live: CapacityBarCard) -> CapacityBarCard {
        guard let held, held.volumeUUID == volumeUUID else { return live }
        return held.card
    }

    /// Copying starts.
    ///
    /// - Parameter read: The number of the latest read of the record.
    mutating func syncStarted(on volumeUUID: String, card: CapacityBarCard, read: Int) {
        held = Held(volumeUUID: volumeUUID, card: card, readAtStart: read)
    }

    /// The sync ended, in any way.
    ///
    /// - Parameter nextRead: The number of the read that follows, or `nil` if
    ///   the record isn't read again: then it lets go at once.
    mutating func syncEnded(on volumeUUID: String, nextRead: Int?) {
        guard held?.volumeUUID == volumeUUID else { return }
        if let nextRead { held?.releasingRead = nextRead } else { held = nil }
    }

    /// A read of the card's record is done, or failed.
    ///
    /// - Parameters:
    ///   - read: Its number; later reads have higher ones.
    ///   - manifest: What was read, or `nil`.
    ///   - record: What the bar says about the record.
    mutating func recordWasRead(on volumeUUID: String, read: Int, manifest: SyncManifest?,
                                record: CapacityEstimate.Record) {
        guard var current = held, current.volumeUUID == volumeUUID else { return }
        if let releasing = current.releasingRead {
            if read >= releasing { held = nil }
        } else if read == current.readAtStart, current.card.record == .reading {
            // Begun before the sync, so it's still the record from then.
            current.card.manifest = manifest
            current.card.record = record
            held = current
        }
    }

    /// The card was unplugged or ejected, or can't be read anymore.
    mutating func cardIsGone(_ volumeUUID: String) {
        if held?.volumeUUID == volumeUUID { held = nil }
    }
}
