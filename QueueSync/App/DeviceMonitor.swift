//
//  DeviceMonitor.swift
//  QueueSync › App
//
//  PURPOSE
//  Watches for disks being connected and disconnected, recognises the
//  user's player's card by its volume UUID, asks about new cards, and ejects.
//
//  HOW IT FITS
//      macOS (NSWorkspace mount/unmount notifications)
//            │
//            ▼
//      DeviceMonitor ──uses──▶ VolumeInfo / VolumeEligibility / DeviceStore (Core)
//            │
//            ▼
//      Sidebar "Players" section, DeviceView, NewDeviceSheet
//
//  SAFETY
//  • Only volumes passing `VolumeEligibility` are ever considered.
//  • A card is "the player" only when its UUID matches one the user confirmed
//    AND the saved bookmark resolves to a volume with that same UUID. A
//    different drive with the same name is never mistaken for it.
//  • Write access comes only from a security-scoped bookmark the user
//    granted for that card in an Open panel.
//  • Before access is granted, we only read volume metadata (name, size,
//    UUID) and whether QueueSync's and Q2 Sync's hidden folders are there.
//    We never list or open files on an unconfirmed drive.
//

import AppKit
import Observation
import OSLog

/// The user's player's card, connected and ready.
struct ConnectedDevice: Equatable {
    /// The saved device record.
    var device: KnownDevice
    /// Live facts about the mounted volume.
    var volume: VolumeInfo
    /// The card root URL with sandbox access (from the bookmark), or `nil`
    /// if access couldn't be restored.
    var accessURL: URL?
    /// Why `accessURL` is `nil`, for the UI.
    var accessProblem: String?
    /// The card's player and firmware, resolved from the catalog.
    var profile: DeviceProfile
    /// How the card is connected: through the player or a card reader.
    var connection: CardConnection = .unknown
    /// When this card was mounted (kept across an eject that failed), so
    /// "since the last connection" questions can be answered.
    var connectedAt: Date = .now
    /// What the player is called on screen (#409).
    var name: String { device.name(on: profile) }
    /// The biggest file its format can hold, or `nil` for no limit (#278).
    var fileSizeLimit: FileSizeLimit? { .of(volume, drive: PlayerWording.drive(profile)) }
}

/// Tracks mounted volumes and the user's player.
@MainActor
@Observable
final class DeviceMonitor {

    // MARK: State the UI reads

    /// The connected player's drives, in the definition's drive order: one
    /// for most players, more for a player with several drives whose drives
    /// are mounted together (docs/PLAYERS.md §7.1). Each has its own access.
    private(set) var connectedDrives: [ConnectedDevice] = []

    /// Which of `connectedDrives` the player's page shows.
    private var showingUUID: String?

    /// The drive showing: the connected card, if one is connected. Most of
    /// the app works on this one (its page, its tools); syncing and
    /// ejecting cover every connected drive. Setting it replaces the drive
    /// with the same UUID, or adds a drive; `nil` drops the drive showing.
    private(set) var connected: ConnectedDevice? {
        get {
            connectedDrives.first { $0.device.volumeUUID == showingUUID } ?? connectedDrives.first
        }
        set {
            guard let newValue else {
                if let showing = connected?.device.volumeUUID { dropDrive(uuid: showing) }
                return
            }
            let uuid = newValue.device.volumeUUID
            if let index = connectedDrives.firstIndex(where: { $0.device.volumeUUID == uuid }) {
                connectedDrives[index] = newValue
            } else {
                connectedDrives.append(newValue)
            }
            if showingUUID == nil { showingUUID = uuid }
        }
    }

    /// Names the connected player whichever drive is showing
    /// (`KnownDevice.playerKey`): the sidebar selects the player by it.
    var connectedPlayerKey: String? { connected?.device.playerKey }

    /// A newly seen eligible drive waiting for the user to say whether it's
    /// their player. Drives the "Is this your player?" sheet.
    var pendingVolume: VolumeInfo?

    /// `pendingVolume`'s siblings (the same USB device) not set up yet: a
    /// player's other drive, set up in the same sheet when the player has
    /// more than one drive (docs/PLAYERS.md §7.1 "Setting up").
    private(set) var pendingSiblings: [VolumeInfo] = []

    /// A sibling of `pendingVolume` already set up for a player with more
    /// than one drive: the pending drive is that player's other drive (a
    /// card put in after setup, say), so the sheet asks only which drive.
    private(set) var pendingSetUpSibling: KnownDevice?

    /// Eligible drives the user postponed ("Later") this session, new drives
    /// that don't look like a player (a card reader, a USB stick), which
    /// don't pop up the setup sheet, and new players plugged in while another
    /// player is connected (they ask once it's gone). Shown in the sidebar
    /// with "Set Up…".
    private(set) var postponedVolumes: [VolumeInfo] = []

    /// The set-up drives mounted at the last `refresh` (connected or not).
    /// A connected player none of whose drives is here was just plugged in;
    /// one already here was switched to (#85).
    private var seenDriveUUIDs: Set<String> = []

    /// Other mounted cards already set up as a player, besides `connected`.
    /// One card is shown at a time; these are listed in the sidebar so you
    /// can switch to one.
    private(set) var otherKnownVolumes: [VolumeInfo] = []

    /// The card to connect to when several known cards are mounted: the
    /// one just set up, or the one the user switched to.
    private var preferredUUID: String?

    /// The last error to show in an alert, if any.
    var errorMessage: String?

    /// The player the user said they have, on the welcome page or by
    /// setting up a card, or the player of the card connected last: picks
    /// the connect steps shown, and is preselected in the setup sheet when
    /// a drive's USB identity names no player and no card is set up for
    /// this one yet (#411). It doesn't name the Connect page
    /// (`connectPageWording` does). Saved in UserDefaults.
    var chosenPlayerID: PlayerID? {
        didSet { UserDefaults.standard.set(chosenPlayerID?.rawValue, forKey: Self.chosenPlayerKey) }
    }

    private static let chosenPlayerKey = "ChosenPlayerID"

    /// `true` while an eject is in progress.
    private(set) var isEjecting = false

    /// Called whenever the user's player connects and is ready (used by
    /// auto-sync).
    var onDeviceConnected: ((ConnectedDevice) -> Void)?

    /// Called with a connected drive's volume UUID when it goes away on
    /// its own (unplugged, or ejected outside QueueSync), so a sync in
    /// progress for it can stop (#98).
    var onDriveUnplugged: ((String) -> Void)?

    /// Called when a set-up player is plugged in while another player
    /// shows (or two are plugged in at once), with its drive that just
    /// mounted: it greys out in the sidebar, and auto-sync queues it or
    /// asks (#85). Called after `onDeviceConnected`, once per plug-in of a
    /// player, with whichever of its drives mounted first.
    var onOtherPlayerPluggedIn: ((KnownDevice, VolumeInfo) -> Void)?

    /// Called when a new drive starts waiting for the "Is this your player?"
    /// sheet, so the user can be told even with the window closed.
    var onNewDriveNeedsSetUp: ((VolumeInfo) -> Void)?

    /// QueueSync's record of the connected card (for the capacity bar), or
    /// `nil` if it couldn't be read.
    private(set) var cardManifest: SyncManifest?

    /// Why the last read of the card's record failed (damaged, or a card
    /// from Q2 Sync), so a `nil` `cardManifest` doesn't mean "still
    /// reading" (#173).
    private var cardReadFailure: CapacityEstimate.Record?

    /// Whether the shown card's record is known, being read or couldn't
    /// be read, for the capacity bar (#173).
    var cardRecordState: CapacityEstimate.Record {
        if cardManifest != nil { return .known }
        return cardReadFailure ?? .reading
    }

    /// Recorded files that aren't on the showing card anymore, deleted in
    /// Finder, say (`CardPresence`, #397): the capacity bar and the marks
    /// leave them out. Empty until the card has been listed. Everything else
    /// goes by the whole `cardManifest`.
    private(set) var cardMissingFiles: Set<String> = []

    /// Goes up when `cardMissingFiles` changes, for `MusicTabCache`.
    private(set) var cardListingID = 0

    /// Keeps the capacity bar's numbers from before a sync while it copies.
    private var barHold = CapacityBarHold()

    /// What the capacity bar shows of the connected card: as it is, or as it
    /// was before the sync under way (#398). Nothing else goes by this.
    var barCard: CapacityBarCard? {
        guard let connected else { return nil }
        let live = CapacityBarCard(totalBytes: connected.volume.totalCapacity ?? 0,
                                   freeBytes: connected.volume.availableCapacity ?? 0,
                                   manifest: cardManifest, missing: cardMissingFiles, record: cardRecordState)
        return barHold.card(for: connected.device.volumeUUID, live: live)
    }

    /// `true` while a sync, Verify Card or the like uses the card: listing
    /// its files waits. Set by `AutoSyncController`.
    @ObservationIgnored var isCardBusy: @MainActor () -> Bool = { false }

    /// Audiobooks, podcasts and photos another firmware left on the
    /// showing drive that its current firmware can't use (#46). Worked
    /// out with each manifest read; empty until then.
    private(set) var cardLeftovers: [LeftoverContent] = []

    /// The Mac-side record of what was on each player's card when last read,
    /// by volume UUID. Lets the library browser mark ""On …"" while the player
    /// is unplugged. Saved whenever the card's manifest is read.
    private(set) var cardContents: [String: CardContentsRecord] = [:]

    /// Cards (volume UUIDs) set up with their choices from Q2 Sync and not
    /// synced since, for the reminder that Q2 Sync can be deleted. Kept in
    /// memory only: quitting first just means no reminder.
    private(set) var cardsWithQ2SyncChoices: Set<String> = []

    /// The reminder was given.
    func forgetQ2SyncChoices(uuid: String) { cardsWithQ2SyncChoices.remove(uuid) }

    // MARK: Private

    /// Saved devices and ignored drives.
    private let store: DeviceStore

    /// The players QueueSync knows: built-in, then the user's own. Rebuilt
    /// when a custom player is saved or deleted.
    private(set) var catalog: PlayerCatalog

    /// The user's own players (`players.json`).
    private let customPlayers: CustomPlayerStore

    /// Cards already reported as set up for a player this version doesn't
    /// know, so the alert shows once per launch.
    private var reportedUnknownPlayerUUIDs: Set<String> = []

    /// Where `cardContents` is saved (Application Support).
    private let contentsStore: CardContentsStore

    /// UUIDs postponed this session (not saved: asked again next launch).
    private var postponedUUIDs: Set<String> = []

    /// How each mounted drive is connected, by volume UUID. Read once per
    /// mount and forgotten when the drive goes away.
    private var connections: [String: CardConnection] = [:]

    /// What each mounted drive reports about its hardware, by volume UUID
    /// (read with the connection), to tell which drives come from the same
    /// player (`DriveSiblings`).
    private var identities: [String: DriveIdentity] = [:]

    /// How each mounted drive is laid out (scheme and sizes), by volume
    /// UUID (read with the connection, for `CardFormatAdvice`).
    private var cardLayouts: [String: CardPartitions] = [:]

    /// Our notification observers, kept so they stay registered.
    private var observers: [NSObjectProtocol] = []

    private static let logger = Logger(subsystem: "com.emediadesigns.QueueSync", category: "device")

    /// Creates the monitor.
    /// - Parameters:
    ///   - store: Where devices are remembered.
    ///   - contentsStore: Where each player's last known contents are kept.
    ///   - customPlayers: The user's own players, added to the built-in ones.
    init(store: DeviceStore = DeviceStore(), contentsStore: CardContentsStore = CardContentsStore(),
         customPlayers: CustomPlayerStore = CustomPlayerStore()) {
        self.store = store
        self.contentsStore = contentsStore
        self.customPlayers = customPlayers
        let catalog = PlayerCatalog.withCustom(customPlayers.players, extra: Self.debugPlayers)
        self.catalog = catalog
        chosenPlayerID = UserDefaults.standard.string(forKey: Self.chosenPlayerKey)
            .map(PlayerID.init(rawValue:))
            .flatMap { catalog.definition($0)?.id }
            // Cards set up before the welcome page asked: their player.
            ?? store.knownDevices.lazy.map(\.playerID).first { catalog.definition($0) != nil }
        comparedVolumeUUID = UserDefaults.standard.string(forKey: Self.comparedVolumeKey)
        for device in store.knownDevices {
            if let record = contentsStore.load(volumeUUID: device.volumeUUID) {
                cardContents[device.volumeUUID] = record
            }
        }
    }

    // MARK: Custom players

    /// The names of the players set up as `player`, each once.
    func cardNames(using player: PlayerID) -> [String] {
        rememberedCards.filter { $0.playerID == player }.map(\.name)
    }

    /// Saves a new or edited custom player, then refreshes the catalog and
    /// the connected card's profile, so an edit applies at once.
    ///
    /// - Throws: `CustomPlayerStoreError` or file-system errors; nothing
    ///   changes then.
    func saveCustomPlayer(_ player: PlayerDefinition) throws {
        try customPlayers.save(player)
        refreshCatalog()
    }

    /// Saves the players an import chose (#18) in one write, then refreshes
    /// the catalog and the connected card's profile.
    ///
    /// - Throws: `CustomPlayerStoreError` or file-system errors; nothing
    ///   changes then.
    func importCustomPlayers(_ players: [PlayerDefinition]) throws {
        guard !players.isEmpty else { return }
        try customPlayers.save(players)
        refreshCatalog()
    }

    /// IDs of the custom players a saved card uses.
    var customPlayerIDsInUse: Set<PlayerID> {
        Set(store.knownDevices.map(\.playerID))
    }

    /// Deletes a custom player no saved card uses.
    ///
    /// - Throws: `CustomPlayerStoreError.inUse` if a card uses it, or
    ///   file-system errors; nothing changes then.
    func deleteCustomPlayer(_ id: PlayerID) throws {
        try customPlayers.delete(id, cards: store.knownDevices)
        refreshCatalog()
        if chosenPlayerID == id { chosenPlayerID = nil }
    }

    /// Rebuilds the catalog from the built-in players in use and the custom
    /// players, and re-reads the connected card's profile from it: after a
    /// custom player changes, or a new player list is applied
    /// (`CatalogUpdateModel`). A sync already running keeps the profile it
    /// started with (its path guard holds its own copy).
    func refreshCatalog() {
        catalog = .withCustom(customPlayers.players, extra: Self.debugPlayers)
        if let device = connected?.device, let profile = device.profile(in: catalog) {
            connected?.profile = profile
        }
    }

    /// Players only Debug builds have (`DebugPlayers`): none in release.
    private static var debugPlayers: [PlayerDefinition] {
        #if DEBUG
        DebugPlayers.all
        #else
        []
        #endif
    }

    /// `true` once any player has been set up on this Mac.
    var hasKnownDevices: Bool { !store.knownDevices.isEmpty }

    /// Every card set up on this Mac.
    var knownDevices: [KnownDevice] { store.knownDevices }

    /// The player models with a card set up on this Mac, in catalog order,
    /// each once (two Q2 cards are one Q2). Players this version doesn't
    /// know are left out.
    var setUpPlayers: [PlayerDefinition] {
        catalog.splitForMenu(setUp: Set(store.knownDevices.map(\.playerID))).yours
    }

    /// The Connect page's title, sidebar row and line under the title.
    var connectPageWording: ConnectPageWording {
        ConnectPageWording(setUpPlayers: setUpPlayers, hasSetUpBefore: hasKnownDevices,
                           chosen: chosenPlayerID.flatMap(catalog.definition))
    }

    /// The SF Symbol of the player a set-up card belongs to, for the
    /// sidebar; a drive's symbol if the player isn't known.
    func playerSymbolName(for volume: VolumeInfo) -> String {
        volume.uuid.flatMap { store.device(withUUID: $0) }.flatMap { $0.profile(in: catalog) }?.playerSymbolName
            ?? "externaldrive"
    }

    /// The sidebar icon for a drive waiting to be set up: its player's when
    /// its USB identity names exactly one, else a drive with a question
    /// mark (a card reader, a USB stick, lookalikes).
    func waitingSymbolName(for volume: VolumeInfo) -> String {
        connection(for: volume).matchedPlayer.flatMap { catalog.definition($0)?.identity.symbolName }
            ?? "externaldrive.badge.questionmark"
    }

    /// The volume UUID of the player the browsers compare with while
    /// nothing is plugged in (#81): set when a player connects, kept when
    /// it's unplugged, and changed by the browsers' toolbar menu (#103). Saved in
    /// UserDefaults.
    var comparedVolumeUUID: String? {
        didSet { UserDefaults.standard.set(comparedVolumeUUID, forKey: Self.comparedVolumeKey) }
    }

    private static let comparedVolumeKey = "ComparedVolumeUUID"

    /// The player the sidebar and its browsers follow (#81): the connected
    /// one, else the one picked (or unplugged last), else the player read
    /// most recently. `nil` before any player has been read.
    var comparedDevice: KnownDevice? {
        ComparedPlayer.choose(connected: connected?.device, savedUUID: comparedVolumeUUID,
                              known: store.knownDevices, records: cardContents)
    }

    /// The players the browsers' toolbar menu lists: every one read.
    var pickablePlayers: [KnownDevice] {
        ComparedPlayer.pickable(known: store.knownDevices, records: cardContents)
    }

    // MARK: Players' names (#409)

    /// What a saved card's player is called on screen.
    func name(of device: KnownDevice) -> String { device.name(in: catalog) }

    /// What it's called while no name is chosen for it.
    func standardName(of device: KnownDevice) -> String { device.standardName(in: catalog) }

    /// What the compared player is called, or `nil` with none.
    var comparedName: String? { comparedDevice.map(name(of:)) }

    /// `true` if a player set up on this Mac is called `name`.
    func hasPlayer(named name: String) -> Bool { store.knownDevices.hasPlayer(named: name, in: catalog) }

    /// The titles of the sidebar's other players (`otherPlayersVolumes`),
    /// by volume UUID.
    var otherPlayersTitles: [String: String] {
        otherPlayersVolumes.compactMap(\.uuid).compactMap(store.device(withUUID:)).listTitles(in: catalog)
    }

    /// The titles in the browsers' "Comparing with" menu, by volume UUID:
    /// the plugged-in players, or with none, every player read.
    var comparingTitles: [String: String] {
        let listed = connected.map { [$0.device] + otherPlayersVolumes.compactMap(\.uuid).compactMap(store.device(withUUID:)) }
            ?? pickablePlayers
        return listed.comparingTitles(in: catalog, lastSynced: cardContents.compactMapValues(\.lastSynced))
    }

    /// Saves the name typed for a player, on every drive of it. An empty
    /// one, or the name it has without one, clears the chosen name.
    ///
    /// - Throws: `DeviceStoreError` or file-system errors from saving.
    func setName(_ typed: String, uuid: String) throws {
        guard let device = store.device(withUUID: uuid) else { return }
        let name = PlayerName.chosen(typed, standard: device.standardName(in: catalog))
        guard name != device.customName else { return }
        try store.setCustomName(name, uuid: uuid)
        // The connected drives' records too, so a later save of theirs
        // doesn't undo it.
        for index in connectedDrives.indices {
            guard let saved = store.device(withUUID: connectedDrives[index].device.volumeUUID) else { continue }
            connectedDrives[index].device.customName = saved.customName
        }
    }

    /// The kinds the sidebar shows a browser for: those turned on for the
    /// compared player (saved settings), Music included, in sidebar order.
    var shownKinds: [ContentKind] {
        comparedDevice?.shownKinds(in: catalog) ?? []
    }

    /// `true` when the Music library is needed: Music is on for the
    /// compared player, or ticked (not applied yet) on the connected
    /// player's Music tab. Otherwise only opening that tab reads it (#81,
    /// #274).
    var wantsMusicLibrary: Bool {
        shownKinds.contains(.music) || shownSyncSettings?.music.isEnabled == true
    }

    /// The player the sidebar browsers judge by (its limits and warnings):
    /// the compared player's.
    var referenceProfile: DeviceProfile? {
        connected?.profile ?? comparedDevice?.profile(in: catalog)
    }

    /// What the connected card's format can hold, for the browsers (#278).
    /// `nil` without a card: its format isn't known then.
    var referenceFileSizeLimit: FileSizeLimit? { connected?.fileSizeLimit }

    /// The compared player and its record, for the browsers' marks. `nil`
    /// when it hasn't been read: a connected player with no record yet
    /// shows no "On …" marks, never another player's (#81).
    var referenceContents: (device: KnownDevice, record: CardContentsRecord)? {
        guard let device = comparedDevice, let record = cardContents[device.volumeUUID] else { return nil }
        return (device, record)
    }

    // MARK: - Watching

    /// Starts watching for mounts and checks what's already connected.
    ///
    /// - Side effects: Registers NSWorkspace notification observers.
    func start() {
        guard observers.isEmpty else { return }
        let center = NSWorkspace.shared.notificationCenter
        let names: [Notification.Name] = [
            NSWorkspace.didMountNotification,
            NSWorkspace.didUnmountNotification,
            NSWorkspace.didRenameVolumeNotification,
        ]
        for name in names {
            // `queue: .main` delivers on the main thread, and
            // `MainActor.assumeIsolated` tells the compiler we know that,
            // so we can call our main-actor method synchronously.
            let observer = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
            observers.append(observer)
        }
        // Save a selection change still waiting when the app quits.
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.flushPendingSave() }
        })
        // Files added or deleted in Finder meanwhile (#272).
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshFreeSpace() }
        })
        refresh()
    }

    /// Reads the connected drives' free space again, for the capacity bar.
    /// macOS says nothing when files on a card change. Only the numbers: a
    /// drive that's gone or renamed is `refresh`'s to handle.
    private func refreshFreeSpace() {
        for index in connectedDrives.indices {
            let current = connectedDrives[index].volume
            guard let fresh = VolumeInfo.read(at: current.url), fresh != current,
                  fresh.uuid == current.uuid, fresh.name == current.name else { continue }
            connectedDrives[index].volume = fresh
        }
        // Not only a change seen just now: `refresh` may have seen it first.
        if cardManifest != nil, let listed = listedFreeBytes, connected?.volume.availableCapacity != listed { listCard() }
    }

    /// Re-reads every mounted volume and updates `connected`,
    /// `pendingVolume` and `postponedVolumes`.
    ///
    /// Re-scanning everything on each notification is simpler and more
    /// robust than tracking individual mount events.
    func refresh() {
        let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: nil, options: [.skipHiddenVolumes]) ?? []
        // Safe to use, and in a format some known player reads (docs/PLAYERS.md
        // §8): a Time Machine disk or a Mac-formatted stick isn't offered.
        // An NTFS card is, only to say why it can't be used (#110).
        var eligible = urls.compactMap(VolumeInfo.read)
            .filter { VolumeEligibility.isEligible($0) && catalog.isWorthOffering($0) }
        // A card busy with a sync can fail a metadata read (or briefly drop
        // out of the mounted list) when another drive is ejected. Before,
        // that disconnected it mid-sync and the sidebar went empty. Only a
        // card whose mount point is really gone counts as unplugged; until
        // then it keeps its last known facts.
        for current in connectedDrives
        where !eligible.contains(where: { $0.uuid == current.device.volumeUUID }) && Self.isStillMounted(current.volume.url) {
            Self.logger.notice("Connected card didn't answer a volume read; still mounted, keeping it")
            eligible.append(VolumeInfo.read(at: current.volume.url)
                .flatMap { $0.uuid == current.device.volumeUUID ? $0 : nil } ?? current.volume)
        }
        updateConnections(for: eligible)

        // 1. Are the connected player's drives still mounted? Each drive
        //    goes on its own; the player stays while any drive is here.
        var unplugged: [String] = []
        for current in connectedDrives where !eligible.contains(where: { $0.uuid == current.device.volumeUUID }) {
            dropDrive(uuid: current.device.volumeUUID)
            unplugged.append(current.device.volumeUUID)
        }
        // Before another player takes over the window below.
        unplugged.forEach { onDriveUnplugged?($0) }

        // 2. Connect to a known device if one is mounted, with its player's
        //    other mounted drives (docs/PLAYERS.md §7.1).
        if connectedDrives.isEmpty, let match = firstKnownDevice(in: eligible) {
            connect(device: match.device, volume: match.volume)
        }
        for current in connectedDrives {
            guard let volume = eligible.first(where: { $0.uuid == current.device.volumeUUID }) else { continue }
            if volume.name != current.volume.name || volume.url.path != current.volume.url.path {
                // Renamed while connected. The mount point moves with the
                // name, so the old access URL no longer leads to the card:
                // resolve the bookmark again (which also takes the new name).
                flushPendingSave()
                current.accessURL?.stopAccessingSecurityScopedResource()
                connect(device: current.device, volume: volume, connectedAt: current.connectedAt)
            } else if let index = connectedDrives.firstIndex(where: { $0.device.volumeUUID == current.device.volumeUUID }) {
                connectedDrives[index].volume = volume // Update free space etc.
            }
        }
        connectSiblingDrives(in: eligible)
        // Plugging the player in: once, with all its drives connected, and
        // only when none of them was already mounted. Switching to a player
        // that was plugged in, or unplugging the one showing so another
        // takes over, isn't plugging it in (#85).
        let isPlugIn = !connectedDrives.isEmpty
            && connectedDrives.allSatisfy { !seenDriveUUIDs.contains($0.device.volumeUUID) }
        if isPlugIn, let connected { onDeviceConnected?(connected) }
        otherKnownVolumes = eligible.filter { volume in
            guard let uuid = volume.uuid else { return false }
            return !connectedDrives.contains { $0.device.volumeUUID == uuid } && store.device(withUUID: uuid) != nil
        }
        // A player is plugged in when none of its drives was mounted
        // before; its second drive mounting later isn't another plug-in.
        let seenPlayers = Set(seenDriveUUIDs.compactMap { store.device(withUUID: $0)?.playerKey })
        var pluggedIn: Set<String> = []
        for volume in otherKnownVolumes {
            guard let uuid = volume.uuid, !seenDriveUUIDs.contains(uuid),
                  let device = store.device(withUUID: uuid),
                  !seenPlayers.contains(device.playerKey),
                  pluggedIn.insert(device.playerKey).inserted else { continue }
            onOtherPlayerPluggedIn?(device, volume)
        }
        seenDriveUUIDs = Set(connectedDrives.map(\.device.volumeUUID) + otherKnownVolumes.compactMap(\.uuid))

        // 3. Unknown drives: ask once, unless ignored or postponed.
        let unknown = eligible.filter { volume in
            guard let uuid = volume.uuid else { return false }
            return store.device(withUUID: uuid) == nil && !store.isIgnored(uuid: uuid)
        }
        // Only drives that look like a player (or can't be told) pop up the
        // sheet; card readers and USB sticks wait quietly in the sidebar.
        let asksByItself: (VolumeInfo) -> Bool = { [self] volume in
            !postponedUUIDs.contains(volume.uuid ?? "") && connection(for: volume).promptsForSetUp
        }
        // A drive's siblings (docs/PLAYERS.md §7.1): the new ones to set up
        // with it, or one already set up for a player with more than one
        // drive. A drive left out at setup (postponed) isn't offered again.
        let notSetUp = Set(unknown.compactMap(\.uuid)).subtracting(postponedUUIDs)
        let group: (VolumeInfo) -> DriveSetUpGroup = { [self] volume in
            DriveSetUpGroup.make(for: volume.uuid ?? "", identities: identities, notSetUp: notSetUp,
                                 known: store.knownDevices, catalog: catalog)
        }
        // Drives are matched by ID, not `==`: a fresh read differs in free
        // space (a newly formatted card changes while macOS writes its
        // Spotlight files), which made Set Up… drop the drive it had just
        // picked, so the sheet never opened.
        if let pending = pendingVolume {
            if let fresh = unknown.first(where: { $0.id == pending.id }) {
                pendingVolume = fresh // Same drive; keep its facts current.
            } else {
                pendingVolume = nil // It was unplugged while we were asking.
            }
        }
        // While a card is connected, only a known player's other drive asks
        // (its card put in, or its built-in memory once the card was set up
        // in a card reader): other new drives wait in the sidebar until it's
        // gone, or until the user clicks Set Up….
        let waitsForConnected: (VolumeInfo) -> Bool = { [self] volume in
            connected != nil && group(volume).setUpSibling == nil
        }
        if pendingVolume == nil {
            pendingVolume = unknown.first { asksByItself($0) && !waitsForConnected($0) }
            if let pendingVolume { onNewDriveNeedsSetUp?(pendingVolume) }
        }
        let pendingGroup = pendingVolume.map(group) ?? DriveSetUpGroup()
        pendingSiblings = unknown.filter { pendingGroup.newSiblings.contains($0.uuid ?? "") }
        pendingSetUpSibling = pendingGroup.setUpSibling
        // The sheet's drives aren't also offered in the sidebar.
        let inSheet = Set([pendingVolume?.id].compactMap { $0 } + pendingSiblings.map(\.id))
        postponedVolumes = unknown.filter {
            !inSheet.contains($0.id) && (!asksByItself($0) || waitsForConnected($0))
        }
    }

    /// `true` if a file system is still mounted at exactly this path.
    ///
    /// Asks the kernel (`statfs`) rather than trusting the volume list:
    /// once a drive is unmounted its mount point is either gone or belongs
    /// to the startup disk, so the mount path no longer matches.
    nonisolated static func isStillMounted(_ url: URL) -> Bool {
        var info = statfs()
        guard statfs(url.path, &info) == 0 else { return false }
        let mountedOn = withUnsafePointer(to: &info.f_mntonname) {
            $0.withMemoryRebound(to: CChar.self, capacity: Int(MAXPATHLEN)) { String(cString: $0) }
        }
        return URL(fileURLWithPath: mountedOn).standardizedFileURL.path == url.standardizedFileURL.path
    }

    /// How a mounted drive is connected (through the player or otherwise).
    func connection(for volume: VolumeInfo) -> CardConnection {
        connections[volume.uuid ?? ""] ?? .unknown
    }

    /// The firmware the setup sheet starts on for a mounted drive set up as
    /// `player` (#200): the one its USB identity proves (#181), else the
    /// maker's own, else the player's only one; `nil` if none settles it.
    func startingFirmware(for volume: VolumeInfo, player: PlayerID) -> FirmwareID? {
        catalog.startingFirmware(of: player, identity: identities[volume.uuid ?? ""])
    }

    /// Advice if the card isn't one volume filling the card, on the
    /// scheme `profile`'s player needs, or was erased through the player's
    /// cable (#408); `nil` if it's fine or its layout couldn't be read.
    func formatAdvice(for volume: VolumeInfo, profile: DeviceProfile) -> CardFormatAdvice? {
        CardFormatAdvice.check(layout: cardLayouts[volume.uuid ?? ""], profile: profile,
                               connection: connection(for: volume), catalog: catalog)
    }

    /// How a mounted drive is partitioned, or `nil` if that isn't known:
    /// through some players' cable, the card's own scheme can't be seen.
    func partitionScheme(for volume: VolumeInfo, profile: DeviceProfile) -> PartitionScheme? {
        guard !connection(for: volume).hidesPartitionTable(for: profile, catalog: catalog) else { return nil }
        return cardLayouts[volume.uuid ?? ""]?.scheme
    }

    /// The mounted volumes from the same USB device as `volume` (a
    /// player's other drive), by volume UUID.
    func siblingUUIDs(of volume: VolumeInfo) -> [String] {
        guard let uuid = volume.uuid else { return [] }
        return DriveSiblings.siblings(of: uuid, in: identities)
    }

    /// Which of `player`'s drives a volume is, or that setup must ask
    /// (docs/PLAYERS.md §7.1). A player with one drive always gets it.
    ///
    /// - Parameters:
    ///   - volume: The volume being set up.
    ///   - player: The player the user picked.
    /// - Returns: The choice, or `nil` if the player isn't known.
    func driveChoice(for volume: VolumeInfo, player: PlayerID) -> DriveChoice? {
        driveChoices(for: [volume], player: player)?.first
    }

    /// Which of `player`'s drives each of several sibling volumes is, set
    /// up together in one sheet, so two volumes never get the same sure
    /// answer (`DriveMatcher.chooseTogether`).
    ///
    /// - Returns: One choice per volume, in order, or `nil` if the player
    ///   isn't known.
    func driveChoices(for volumes: [VolumeInfo], player: PlayerID) -> [DriveChoice]? {
        guard let definition = catalog.definition(player) else { return nil }
        let inputs = volumes.map { volume in
            // Drives of this player already set up from the same USB device.
            let taken = Set(siblingUUIDs(of: volume).compactMap { sibling -> DriveID? in
                guard let device = store.device(withUUID: sibling), device.playerID == player else { return nil }
                return definition.storage.drive(device.driveID).id
            })
            return DriveMatcher.Input(connection: connection(for: volume),
                                      volumeName: volume.name,
                                      diskModel: identities[volume.uuid ?? ""]?.diskModel,
                                      diskBytes: diskBytes(for: volume),
                                      siblingDrives: taken)
        }
        return DriveMatcher.chooseTogether(for: definition, inputs)
    }

    /// The size of the disk a volume is on (the whole card where its layout
    /// could be read), else the volume's own size.
    func diskBytes(for volume: VolumeInfo) -> Int64? {
        cardLayouts[volume.uuid ?? ""]?.cardBytes ?? volume.totalCapacity
    }

    /// Reads the connection (and card layout) of newly mounted drives
    /// and forgets drives that went away.
    private func updateConnections(for volumes: [VolumeInfo]) {
        let mounted = Set(volumes.compactMap(\.uuid))
        connections = connections.filter { mounted.contains($0.key) }
        cardLayouts = cardLayouts.filter { mounted.contains($0.key) }
        identities = identities.filter { mounted.contains($0.key) }
        for volume in volumes {
            guard let uuid = volume.uuid, connections[uuid] == nil else { continue }
            let identity = DriveIdentityReader.identity(forVolumeAt: volume.url)
            identities[uuid] = identity
            let connection = CardConnection.classify(identity, catalog: catalog)
            connections[uuid] = connection
            Self.logger.notice("Drive connection: \(connection.logName, privacy: .public)")
            // Through some players the Mac sees only the card's volume, as a
            // whole disk. It's read there too: a partition table that shows
            // up means the card was erased through the cable (#408).
            // `CardFormatAdvice` knows what to make of either.
            if let layout = DriveIdentityReader.cardLayout(forVolumeAt: volume.url, volumeName: volume.name) {
                cardLayouts[uuid] = layout
                Self.logger.notice("Partition scheme: \(layout.scheme.displayName, privacy: .public); volume \(layout.volumeBytes ?? -1) of \(layout.cardBytes ?? -1) bytes")
            }
        }
    }

    /// Connects the connected player's other mounted drives, and puts the
    /// drives in the definition's order (docs/PLAYERS.md §7.1). A drive
    /// that mounts after the player connected joins it without counting as
    /// plugging the player in.
    private func connectSiblingDrives(in volumes: [VolumeInfo]) {
        guard let first = connectedDrives.first,
              let storage = catalog.definition(first.device.playerID)?.storage else { return }
        let wanted = ConnectedPlayerDrives.uuids(device: first.device, known: store.knownDevices,
                                                 mountedUUIDs: Set(volumes.compactMap(\.uuid)), storage: storage)
        for uuid in wanted where !connectedDrives.contains(where: { $0.device.volumeUUID == uuid }) {
            guard let device = store.device(withUUID: uuid),
                  let volume = volumes.first(where: { $0.uuid == uuid }) else { continue }
            connect(device: device, volume: volume)
        }
        let order = connectedDrives.map(\.device.volumeUUID)
        connectedDrives.sort { a, b in
            let rank = { (uuid: String) in wanted.firstIndex(of: uuid) ?? (wanted.count + (order.firstIndex(of: uuid) ?? 0)) }
            return rank(a.device.volumeUUID) < rank(b.device.volumeUUID)
        }
    }

    /// Finds the first mounted volume whose UUID belongs to a confirmed card.
    ///
    /// - Parameter volumes: Eligible mounted volumes.
    /// - Returns: The volume and its saved record, or `nil`.
    private func firstKnownDevice(in volumes: [VolumeInfo]) -> (volume: VolumeInfo, device: KnownDevice)? {
        // The preferred card first (just set up, or switched to).
        let ordered = volumes.filter { $0.uuid != nil && $0.uuid == preferredUUID }
            + volumes.filter { $0.uuid == nil || $0.uuid != preferredUUID }
        for volume in ordered {
            if let uuid = volume.uuid, let device = store.device(withUUID: uuid) {
                guard device.profile(in: catalog) != nil else {
                    reportUnknownPlayer(device)
                    continue
                }
                return (volume, device)
            }
        }
        return nil
    }

    // MARK: - Connecting

    /// Tells the user, once per launch, that a card was set up for a player
    /// or firmware this version of QueueSync doesn't know, so it's left
    /// alone (unknown is cautious: docs/PLAYERS.md, principle 7).
    private func reportUnknownPlayer(_ device: KnownDevice) {
        guard reportedUnknownPlayerUUIDs.insert(device.volumeUUID).inserted else { return }
        Self.logger.notice("Card set up for an unknown player: \(device.playerID.rawValue, privacy: .public)")
        errorMessage = "“\(name(of: device))” was set up for a player this version of QueueSync doesn't know, so QueueSync won't use it. Update QueueSync to use this card."
    }

    /// Restores sandbox access to a known card from its bookmark.
    ///
    /// - Parameters:
    ///   - device: The saved record.
    ///   - volume: The mounted volume with the matching UUID.
    ///   - connectedAt: When the card was mounted; pass the old value when
    ///     reconnecting after a failed eject or a rename.
    /// - Side effects: Adds the card to `connectedDrives` (or replaces it
    ///   there) and starts security-scoped access (balanced in
    ///   `dropDrive`); may save a new card name or a refreshed bookmark in
    ///   the store. `refresh` calls `onDeviceConnected` once the player's
    ///   drives are in; a failed eject or a rename, where the card never
    ///   left, doesn't.
    private func connect(device: KnownDevice, volume: VolumeInfo, connectedAt: Date = .now) {
        var device = device
        guard let profile = device.profile(in: catalog) else {
            reportUnknownPlayer(device)
            return
        }
        // The Connect page shows this player's steps next time it's empty.
        if chosenPlayerID != device.playerID { chosenPlayerID = device.playerID }
        // The browsers keep comparing with it once it's unplugged (#81).
        if comparedVolumeUUID != device.volumeUUID { comparedVolumeUUID = device.volumeUUID }
        if device.followVolumeName(volume.name) {
            try? store.upsert(device)
        }
        let connection = connection(for: volume)
        var isStale = false
        do {
            let url = try URL(resolvingBookmarkData: device.bookmarkData,
                              options: [.withSecurityScope],
                              bookmarkDataIsStale: &isStale)
            guard url.startAccessingSecurityScopedResource() else {
                throw CocoaError(.fileReadNoPermission)
            }
            // Double-check the bookmark leads to the SAME card.
            guard VolumeInfo.read(at: url)?.uuid == device.volumeUUID else {
                url.stopAccessingSecurityScopedResource()
                connected = ConnectedDevice(device: device, volume: volume, accessURL: nil,
                                            accessProblem: "The saved access points to a different drive. Allow access again.",
                                            profile: profile,
                                            connection: connection, connectedAt: connectedAt)
                return
            }
            if isStale, let fresh = try? url.bookmarkData(options: [.withSecurityScope]) {
                device.bookmarkData = fresh
                try? store.upsert(device)
            }
            connected = ConnectedDevice(device: device, volume: volume, accessURL: url, accessProblem: nil,
                                        profile: profile, connection: connection, connectedAt: connectedAt)
            if connected?.device.volumeUUID == device.volumeUUID { reloadManifest() }
            Self.logger.notice("Connected to a known card")
        } catch {
            connected = ConnectedDevice(device: device, volume: volume, accessURL: nil,
                                        accessProblem: "QueueSync no longer has permission to use this card. Allow access again.",
                                        profile: profile,
                                        connection: connection, connectedAt: connectedAt)
        }
    }

    /// Clears the connected player (every drive) and releases sandbox access.
    private func disconnect() {
        for drive in connectedDrives { dropDrive(uuid: drive.device.volumeUUID) }
    }

    /// Drops one connected drive (unplugged, or with the whole player) and
    /// releases its access. If it was showing, the player's next drive
    /// shows instead.
    private func dropDrive(uuid: String) {
        guard let index = connectedDrives.firstIndex(where: { $0.device.volumeUUID == uuid }) else { return }
        flushPendingSave()
        barHold.cardIsGone(uuid)
        // Unapplied edits go with the card (unplugged, or switched to
        // another player), as in Finder.
        unappliedChanges.discard(volumeUUID: uuid)
        let drive = connectedDrives.remove(at: index)
        drive.accessURL?.stopAccessingSecurityScopedResource()
        if showingUUID == uuid {
            showingUUID = connectedDrives.first?.device.volumeUUID
            clearCardRecord()
            manifestReadGeneration += 1 // Drop a read still in flight.
            if showingUUID != nil { reloadManifest() }
        }
    }

    /// Re-reads the card's manifest (read-only), e.g. after a sync.
    ///
    /// Read and decoded in the background: the manifest is several MB on a
    /// big card, and reading it on the main thread over the player's USB froze
    /// the window. Until it arrives, the previous value stays (or `nil`
    /// on a new connection: the capacity bar says "Calculating…", #173).
    /// A read that finishes after the card changed is dropped.
    func reloadManifest() {
        guard let current = connected, let root = current.accessURL else {
            manifestReadGeneration += 1
            clearCardRecord()
            if let uuid = connected?.device.volumeUUID { barHold.cardIsGone(uuid) }
            return
        }
        // Reading again: "couldn't be read" becomes "Calculating…" until
        // this read ends.
        cardReadFailure = nil
        stopListingCard()
        manifestReadGeneration += 1
        let generation = manifestReadGeneration
        let uuid = current.device.volumeUUID
        let profile = current.profile
        let contentsStore = contentsStore
        let previous = cardContents[uuid]
        Task { [weak self] in
            typealias Read = (manifest: SyncManifest, record: CardContentsRecord, leftovers: [LeftoverContent])
            let (read, failure) = await Task.detached(priority: .userInitiated) { () -> (Read?, CapacityEstimate.Record?) in
                let manifest: SyncManifest
                do {
                    manifest = try SyncManifest.load(cardRoot: root, profile: profile)
                } catch ManifestError.setUpByQ2Sync {
                    // Not synced anymore, so no "On Player" marks either.
                    contentsStore.remove(volumeUUID: uuid)
                    return (nil, .fromQ2Sync)
                } catch {
                    return (nil, .unreadable)
                }
                // Keep the Mac-side note in step. A manifest that couldn't be
                // read leaves the old note alone rather than claiming the
                // card is empty. One made from this same record stays until
                // the card is listed: it already leaves out missing files.
                var record = CardContentsRecord(volumeUUID: uuid, manifest: manifest)
                if var previous, previous.isPart(of: record) {
                    previous.checkedAt = .now
                    record = previous
                }
                contentsStore.save(record)
                // Lists only folders of kinds this firmware can't use.
                let leftovers = LeftoverContentFinder.find(profile: profile, manifest: manifest) { folder in
                    LeftoverContentFinder.listFiles(in: folder, cardRoot: root)
                }
                return ((manifest, record, leftovers), nil)
            }.value
            guard let self, generation == self.manifestReadGeneration,
                  self.connected?.device.volumeUUID == uuid else { return }
            // After a sync, what was missing may be back.
            if read?.manifest.updatedAt != self.cardManifest?.updatedAt { self.setMissingFiles([]) }
            self.cardManifest = read?.manifest
            self.cardReadFailure = failure
            self.cardLeftovers = read?.leftovers ?? []
            if let record = read?.record { self.cardContents[uuid] = record }
            if failure == .fromQ2Sync { self.cardContents[uuid] = nil }
            self.barHold.recordWasRead(on: uuid, read: generation, manifest: read?.manifest, record: self.cardRecordState)
            if read != nil { self.listCard() }
        }
    }

    /// Counts manifest reads, so only the latest one is used.
    @ObservationIgnored private var manifestReadGeneration = 0

    /// Forgets the shown card's record, when it goes or another one shows.
    private func clearCardRecord() {
        stopListingCard()
        cardManifest = nil
        cardReadFailure = nil
        cardLeftovers = []
        setMissingFiles([])
    }

    private func setMissingFiles(_ files: Set<String>) {
        guard files != cardMissingFiles else { return }
        cardMissingFiles = files
        cardListingID += 1
    }

    // MARK: - Files deleted from the card (#397)

    /// The listing under way.
    @ObservationIgnored private var listingTask: Task<Void, Never>?

    /// The card's free space when it was last listed.
    @ObservationIgnored private var listedFreeBytes: Int64?

    /// Looks for recorded files that aren't on the card anymore, in the
    /// background: about 5 to 10 ms a folder on a slow card. It waits while
    /// something else uses the card, and stops between two folders. A result
    /// that comes after the card or its record changed is dropped; without
    /// one, the bar and the marks stay as they were.
    private func listCard() {
        stopListingCard()
        guard let current = connected, let root = current.accessURL, let manifest = cardManifest else { return }
        let uuid = current.device.volumeUUID
        let generation = manifestReadGeneration
        let stateFolder = current.profile.appStateFolderName
        let contentsStore = contentsStore
        listedFreeBytes = current.volume.availableCapacity
        listingTask = Task { [weak self] in
            let listing = Task.detached(priority: .utility) {
                await CardPresence.missingFiles(in: manifest, cardRoot: root, stateFolder: stateFolder) {
                    while !Task.isCancelled, await self?.isCardBusy() == true {
                        try? await Task.sleep(for: .milliseconds(500))
                    }
                    return !Task.isCancelled
                }
            }
            let missing = await withTaskCancellationHandler { await listing.value } onCancel: { listing.cancel() }
            guard let self, let missing, !Task.isCancelled, generation == self.manifestReadGeneration,
                  self.connected?.device.volumeUUID == uuid else { return }
            self.setMissingFiles(missing)
            // The Mac-side note says the same as the marks, also once the
            // player is unplugged.
            let record = CardContentsRecord(volumeUUID: uuid, manifest: manifest.leavingOut(missing))
            self.cardContents[uuid] = record
            await Task.detached { contentsStore.save(record) }.value
        }
    }

    /// Stops the listing: the card is going, or its record is read again.
    private func stopListingCard() {
        listingTask?.cancel()
        listingTask = nil
    }

    /// Updates free space and the manifest after the card's contents changed.
    func reloadCardInfo() {
        refresh()
        reloadManifest()
    }

    /// A sync starts copying to this drive: the capacity bar keeps its
    /// numbers until `syncEnded(on:)` and the record's read after it (#398).
    func syncStarted(on uuid: String) {
        guard connected?.device.volumeUUID == uuid, let barCard else { return }
        barHold.syncStarted(on: uuid, card: barCard, read: manifestReadGeneration)
    }

    /// The sync to this drive ended, however it did: updates free space and
    /// the record if the drive shows, then the capacity bar.
    func syncEnded(on uuid: String) {
        if connected?.device.volumeUUID == uuid { reloadCardInfo() }
        let isBeingRead = connected?.device.volumeUUID == uuid && connected?.accessURL != nil
        barHold.syncEnded(on: uuid, nextRead: isBeingRead ? manifestReadGeneration : nil)
    }

    // MARK: - First-connection flow

    /// Why a drive can't be set up because it's from Q2 Sync (#388), or
    /// `nil`. Works before access is granted: the sandbox lets the app see
    /// that a folder is there, not open it (tested with a disk image). If it
    /// can't tell, `confirm` checks again once access is given.
    func q2SyncProblem(with volume: VolumeInfo, profile: DeviceProfile) -> ManifestError? {
        do {
            try Q2SyncCard.check(cardRoot: volume.url, profile: profile)
        } catch let error as ManifestError where error.helpAnchor != nil {
            return error
        } catch {}
        return nil
    }

    /// The user confirmed a drive is their player's card. Asks macOS for
    /// write access to it via an Open panel, then remembers it.
    ///
    /// - Parameters:
    ///   - volume: The drive the user confirmed.
    ///   - player: The player they said it belongs to.
    ///   - firmware: The firmware they said it runs.
    ///   - drive: Which of the player's drives it is, or `nil` for its
    ///     only drive (or its Card drive).
    ///   - customName: The name chosen for a new player, if any
    ///     (`PlayerName.chosen`). A card set up already keeps its own.
    ///   - leavingOut: Siblings the user left out of this setup (their
    ///     tick cleared). Once access is granted they're postponed, like
    ///     Later; if it isn't, nothing changes.
    ///   - q2SyncChoices: The card's choices from Q2 Sync
    ///     (`Q2SyncImport`), to start with instead of none.
    /// - Returns: `true` if access was granted and the card saved.
    /// - Side effects: Shows an Open panel; saves the device; connects. A
    ///   sibling of the card still to set up becomes `pendingVolume`, so
    ///   the sheet stays up for it (`refresh`).
    @discardableResult
    func confirm(_ volume: VolumeInfo, player: PlayerID, firmware: FirmwareID, drive: DriveID? = nil,
                 customName: String? = nil, leavingOut: [VolumeInfo] = [], q2SyncChoices: DeviceSyncSettings? = nil) -> Bool {
        guard let uuid = volume.uuid,
              let profile = catalog.profile(player: player, firmware: firmware, drive: drive) else { return false }

        guard let grantedURL = CardAccessPanel.requestAccess(to: volume, yourDrive: PlayerWording.yourDrive(profile)) else {
            return false // User cancelled; the sheet stays so they can try again.
        }
        defer { grantedURL.stopAccessingSecurityScopedResource() }

        // The user must have picked the card's root, not another folder.
        guard grantedURL.standardizedFileURL.path == volume.url.standardizedFileURL.path,
              VolumeInfo.read(at: grantedURL)?.uuid == uuid else {
            errorMessage = "Please select the \(PlayerWording.drive(profile)) itself (“\(volume.name)”), not a folder on it or another drive."
            return false
        }

        // A card from Q2 Sync, or one that can't be checked for it, isn't
        // set up (#388).
        do {
            try Q2SyncCard.check(cardRoot: grantedURL, profile: profile)
        } catch {
            errorMessage = error.localizedDescription
            return false
        }

        do {
            let bookmark = try grantedURL.bookmarkData(options: [.withSecurityScope])
            // Save a selection change still waiting, so it's in the record
            // that Allow Access… keeps (only the bookmark is replaced).
            flushPendingSave()
            try store.rememberAccess(uuid: uuid, name: volume.name, playerID: player, firmwareID: firmware,
                                     driveID: drive, bookmarkData: bookmark, customName: customName,
                                     startingWith: q2SyncChoices)
            if q2SyncChoices != nil { cardsWithQ2SyncChoices.insert(uuid) }
            // A player's drives are saved as one group, so they're shown and
            // set together even when only one is mounted (docs/PLAYERS.md §7.1).
            if catalog.definition(player)?.storage.hasManyDrives == true {
                try store.joinPlayerGroup(uuid: uuid, siblingUUIDs: siblingUUIDs(of: volume))
            }
            chosenPlayerID = player
            pendingVolume = nil
            postponedUUIDs.remove(uuid)
            postponedUUIDs.formUnion(leavingOut.compactMap(\.uuid))
            // Show the card just set up, even if another player card is
            // connected too (before, the first one found won, and the new
            // card seemed to vanish from the sidebar).
            preferredUUID = uuid
            disconnect()
            refresh()
            return true
        } catch {
            errorMessage = "Couldn't remember this \(PlayerWording.drive(profile)): \(error.localizedDescription)"
            return false
        }
    }

    /// The lines under the connected player in the sidebar, one per drive,
    /// or none for a player with one drive (docs/PLAYERS.md §7.1).
    var connectedDriveLines: [PlayerDriveLine] {
        guard let current = connected,
              let storage = catalog.definition(current.device.playerID)?.storage else { return [] }
        return PlayerDriveLine.lines(showing: current.device, siblings: store.siblings(of: current.device),
                                     connectedUUIDs: Set(connectedDrives.map(\.device.volumeUUID)),
                                     storage: storage)
    }

    /// The other saved drives of `device`'s player, each with its name,
    /// mounted or not (docs/PLAYERS.md §7.1), for the duplicate warning.
    func siblingDrives(of device: KnownDevice) -> [(name: String, device: KnownDevice)] {
        guard let storage = catalog.definition(device.playerID)?.storage, storage.hasManyDrives else { return [] }
        return store.siblings(of: device).map { (storage.drive($0.driveID).name, $0) }
    }

    /// The name of a connected drive for sentences about one of several
    /// ("Built-in"), or `nil` for a player with one drive.
    func driveName(of drive: ConnectedDevice) -> String? {
        guard let storage = catalog.definition(drive.device.playerID)?.storage, storage.hasManyDrives else { return nil }
        return storage.drive(drive.device.driveID).name
    }

    /// Other mounted cards set up, less the connected player's own drives
    /// (they're listed under it).
    var otherPlayersVolumes: [VolumeInfo] {
        let ownDrives = Set(connectedDriveLines.compactMap(\.volumeUUID))
        return otherKnownVolumes.filter { !ownDrives.contains($0.uuid ?? "") }
    }

    /// Shows another connected drive of the player. Nothing disconnects,
    /// so nothing that runs on plugging in runs again, and each drive's
    /// unapplied edits stay its own.
    ///
    /// - Parameter uuid: The volume UUID of one of `connectedDrives`.
    func showDrive(uuid: String) {
        guard uuid != connected?.device.volumeUUID,
              connectedDrives.contains(where: { $0.device.volumeUUID == uuid }) else { return }
        flushPendingSave()
        showingUUID = uuid
        clearCardRecord()
        reloadManifest()
    }

    /// Every plugged-in player that's set up (showing or not), by
    /// `KnownDevice.playerKey`, with its mounted drives.
    var mountedPlayers: [String: [String]] {
        var players: [String: [String]] = [:]
        let uuids = connectedDrives.map(\.device.volumeUUID) + otherKnownVolumes.compactMap(\.uuid)
        for uuid in uuids {
            guard let device = store.device(withUUID: uuid) else { continue }
            players[device.playerKey, default: []].append(uuid)
        }
        return players
    }

    /// Shows another mounted card instead of the connected one.
    ///
    /// - Parameter volume: One of `otherKnownVolumes`.
    /// - Side effects: Releases the current card's access and connects to
    ///   the other one. It was already plugged in, so its "When this player
    ///   connects" setting doesn't run (#85). Callers must not switch while
    ///   a card is busy.
    func switchTo(_ volume: VolumeInfo) {
        guard let uuid = volume.uuid, store.device(withUUID: uuid) != nil else { return }
        preferredUUID = uuid
        disconnect()
        refresh()
    }

    /// Re-grants access for the connected card (e.g. after a stale bookmark).
    func regrantAccess() {
        guard let current = connected else { return }
        // Stay connected while the Open panel is up: `confirm` reconnects
        // with the new access only if it's granted, so cancelling (or
        // picking the wrong folder) leaves the player in the sidebar.
        // The drive is passed so the panel calls it by its own word.
        confirm(current.volume, player: current.device.playerID, firmware: current.device.firmwareID,
                drive: current.device.driveID)
    }

    /// The user said to ignore the drive (it isn't a player's card).
    /// Remembered permanently.
    ///
    /// - Parameter withSiblings: Also ignore `pendingSiblings`, when the
    ///   sheet showed them.
    func ignoreDrive(_ volume: VolumeInfo, withSiblings: Bool = false) {
        guard let uuid = volume.uuid else { return }
        for sibling in withSiblings ? pendingSiblings.compactMap(\.uuid) : [] {
            try? store.ignore(uuid: sibling)
        }
        try? store.ignore(uuid: uuid)
        pendingVolume = nil
        refresh()
    }

    /// The user wants to decide later. Asked again next launch.
    ///
    /// - Parameter withSiblings: Also postpone `pendingSiblings`, when the
    ///   sheet showed them.
    func postpone(_ volume: VolumeInfo, withSiblings: Bool = false) {
        guard let uuid = volume.uuid else { return }
        if withSiblings { postponedUUIDs.formUnion(pendingSiblings.compactMap(\.uuid)) }
        postponedUUIDs.insert(uuid)
        pendingVolume = nil
        refresh()
    }


    /// Forgets every "Ignore This Drive" answer, so those drives are offered again.
    func clearIgnoredDrives() {
        try? store.clearIgnored()
        refresh()
    }

    /// Re-opens the setup sheet for a postponed drive, with its postponed
    /// siblings, so a player's drives are set up together again.
    func setUp(_ volume: VolumeInfo) {
        postponedUUIDs.remove(volume.uuid ?? "")
        postponedUUIDs.subtract(siblingUUIDs(of: volume))
        pendingVolume = volume
        refresh()
    }

    // MARK: - Managing the known device

    /// Changes which firmware the connected player runs.
    func setFirmware(_ firmware: FirmwareID) {
        guard var device = connected?.device,
              let profile = catalog.profile(player: device.playerID, firmware: firmware, drive: device.driveID) else { return }
        device.firmwareID = firmware
        do {
            // The player runs one firmware, whichever drive is showing.
            try store.upsertSharingPlayerSettings(device)
            connected?.device = device
            connected?.profile = profile
            reloadOtherConnectedDrives()
            // What's left from the other firmware depends on this one.
            reloadManifest()
        } catch {
            errorMessage = "Couldn't save the firmware choice: \(error.localizedDescription)"
        }
    }

    /// `true` if the connected card holds songs QueueSync put there. Then an
    /// empty selection is a real choice (remove them all); otherwise
    /// there's nothing to sync yet.
    var cardHasQueueSyncSongs: Bool {
        !(cardManifest?.entries.isEmpty ?? true)
    }

    /// `true` if the connected card holds anything QueueSync put there
    /// (songs, audiobooks, podcasts, photos…). A sync that chooses nothing then still has
    /// something to do: offer to remove it.
    var cardHasQueueSyncContent: Bool {
        cardHasQueueSyncSongs || !(cardManifest?.audiobooks?.isEmpty ?? true)
            || !(cardManifest?.podcasts?.isEmpty ?? true)
            || !(cardManifest?.photos?.isEmpty ?? true)
    }

    // MARK: - Unapplied changes (Revert / Apply)

    /// Edits made on the player's page and not applied yet, like Finder's
    /// iPod page. Kept in memory only: quitting throws them away.
    private(set) var unappliedChanges = UnappliedChanges()

    /// What the player's page shows for the connected player: its unapplied edits,
    /// or the saved settings.
    var shownSyncSettings: DeviceSyncSettings? {
        connected.map { unappliedChanges.settings(for: $0.device) }
    }

    /// `true` when no kind of content (music, audiobooks…) chooses
    /// anything for the connected player and its card holds nothing
    /// QueueSync put there to remove, so a sync would do nothing.
    var hasNothingToSync: Bool {
        guard let connected, let shown = shownSyncSettings else { return true }
        return shown.choosesNothing(on: connected.profile) && !cardHasQueueSyncContent
    }

    /// `true` if the connected player has edits waiting for Revert or Apply.
    var hasUnappliedChanges: Bool {
        connected.map { unappliedChanges.hasChanges(for: $0.device) } ?? false
    }

    /// Edits the connected player's settings without saving them (until Apply).
    ///
    /// - Parameter change: Edits a copy of the shown settings in place.
    func editSyncSettings(_ change: (inout DeviceSyncSettings) -> Void) {
        guard let device = connected?.device else { return }
        unappliedChanges.edit(device, change)
    }

    /// Revert: puts the connected player's saved settings back on its page.
    func revertUnappliedChanges() {
        guard let uuid = connected?.device.volumeUUID else { return }
        unappliedChanges.discard(volumeUUID: uuid)
    }

    /// Apply: saves the connected player's edits now.
    ///
    /// - Returns: `true` if there were edits and they were saved.
    /// - Side effects: Writes `devices.json` in the app's container.
    @discardableResult
    func applyUnappliedChanges() -> Bool {
        guard let device = connected?.device,
              let changes = unappliedChanges.changes(for: device) else { return false }
        saveSyncSettings(changes)
        unappliedChanges.discard(volumeUUID: device.volumeUUID)
        return true
    }

    /// Throws away every unapplied edit: called on leaving the player's page
    /// and when the player disconnects, as Finder does.
    func discardUnappliedChanges() {
        unappliedChanges.discardAll()
    }

    /// Saves sync settings for the connected player at once.
    ///
    /// - Parameter settings: Every kind of content's settings. A new kind
    ///   (audiobooks…) is saved here too.
    private func saveSyncSettings(_ settings: DeviceSyncSettings) {
        setSelection(settings.music)
        flushPendingSave()
        if connected?.device.effectiveAudiobooks != settings.audiobooks {
            updateConnectedDevice { $0.audiobooks = settings.audiobooks }
        }
        if connected?.device.effectivePodcasts != settings.podcasts {
            updateConnectedDevice { $0.podcasts = settings.podcasts }
        }
        if connected?.device.effectivePhotos != settings.photos {
            updateConnectedDevice { $0.photos = settings.photos }
        }
    }

    /// Saves a new sync selection for the connected player.
    ///
    /// - Parameter selection: The updated selection.
    /// - Side effects: Writes `devices.json` in the app's container.
    func setSelection(_ selection: SyncSelection) {
        guard var device = connected?.device, device.selection != selection else { return }
        device.selection = selection
        connected?.device = device
        // Saved to disk half a second after the last click, not on every
        // click (each save rewrites every player's settings). `flushPendingSave`
        // saves at once before a sync, on disconnect and when quitting.
        pendingSelection = (device.volumeUUID, selection)
        pendingSelectionSave?.cancel()
        pendingSelectionSave = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            self?.flushPendingSave()
        }
    }

    /// A selection change not saved to disk yet, and its timer.
    @ObservationIgnored private var pendingSelection: (uuid: String, selection: SyncSelection)?
    @ObservationIgnored private var pendingSelectionSave: Task<Void, Never>?

    /// Saves a pending selection change now, if there is one. Merged into
    /// the stored record, so other settings saved meanwhile aren't undone.
    func flushPendingSave() {
        pendingSelectionSave?.cancel()
        pendingSelectionSave = nil
        guard let pending = pendingSelection else { return }
        pendingSelection = nil
        guard var device = store.device(withUUID: pending.uuid) else { return }
        device.selection = pending.selection
        do {
            try store.upsert(device)
        } catch {
            errorMessage = "Couldn't save your selection: \(error.localizedDescription)"
        }
    }

#if FIRMWARE_INSTALL

    /// Saves the firmware version the user typed in (blank clears it).
    func setInstalledFirmwareVersion(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        updateConnectedDevice(playerWide: true) { $0.installedFirmwareVersion = trimmed.isEmpty ? nil : trimmed }
    }

    /// Hides a firmware release until a newer one comes out.
    func dismissFirmwareRelease(_ tag: String) {
        updateConnectedDevice(playerWide: true) { $0.dismissedFirmwareRelease = tag }
    }

    /// Turns the install sheet's stock-first question on or off for the
    /// connected Q2.
    func setAsksForStockFirmware(_ asks: Bool) {
        updateConnectedDevice(playerWide: true) { $0.asksForStockFirmware = asks }
    }

    /// Records that firmware was put on the card, waiting for the player to
    /// install it (or clears that record with `nil`).
    func setPendingFirmwareInstall(_ pending: PendingFirmwareInstall?) {
        updateConnectedDevice { $0.pendingFirmwareInstall = pending }
    }

    /// The user confirmed the player installed the pending firmware: switch
    /// the device to it and record its version.
    /// The firmware file stays this drive's, but the player now runs the
    /// new firmware, so its other drives change too.
    func completePendingFirmwareInstall() {
        defer { reloadManifest() } // What's left from the old firmware changes.
        updateConnectedDevice(playerWide: true) { device in
            guard let image = device.pendingFirmwareInstall?.image else { return }
            device.firmwareID = image.firmwareID
            // The version is kept only for a firmware with update checks,
            // which compare it with the latest release.
            let profile = device.profile(in: catalog)
            device.installedFirmwareVersion = profile?.extensions.contains(.firmwareUpdateCheck) == true
                ? image.version : nil
            device.dismissedFirmwareRelease = nil
            device.pendingFirmwareInstall = nil
        }
    }

#endif

    /// Turns album covers on or off for the connected player.
    func setAlbumCovers(_ on: Bool) {
        updateConnectedDevice(playerWide: true) { $0.albumCovers = on }
    }

    /// Saves the General tab's conversion boxes (#14, #118), for every
    /// drive of the player, like covers. Takes effect at the next sync.
    func setMusicConversion(_ conversion: MusicConversion) {
        updateConnectedDevice(playerWide: true) { $0.musicConversion = conversion }
    }

    /// Turns "only changed playlists up for import" on or off.
    func setImportOnlyChangedPlaylists(_ on: Bool) {
        updateConnectedDevice { $0.importOnlyChangedPlaylists = on }
    }

    /// Asks for (or clears) a full playlist re-import at the next sync.
    func setReimportAllPlaylists(_ on: Bool) {
        updateConnectedDevice { $0.reimportAllPlaylists = on ? true : nil }
    }

    /// Changes what happens when this player connects.
    func setAutoSync(_ mode: AutoSyncMode) {
        updateConnectedDevice(playerWide: true) { $0.autoSync = mode }
    }

    /// Changes the answers this player's automatic syncs use (#99).
    func setAutoSyncAnswers(_ answers: AutoSyncAnswers) {
        updateConnectedDevice(playerWide: true) { $0.autoSyncAnswers = answers }
    }

    // MARK: Sync Complete's everyday steps (#290)

    /// Whether Sync Complete leaves out this player's everyday steps.
    func hidesSyncSteps(uuid: String) -> Bool {
        store.device(withUUID: uuid)?.hidesSyncSteps == true
    }

    /// Saves Sync Complete's "Don't show these steps again", or the General tab's
    /// "Show what to do next after a sync", its opposite, for every drive
    /// of the player. By UUID: the player that synced may not be the one
    /// showing, or connected, anymore.
    func setHidesSyncSteps(_ hides: Bool, uuid: String) {
        do {
            try store.setHidesSyncSteps(hides, uuid: uuid)
        } catch {
            errorMessage = "Couldn't save the player's settings: \(error.localizedDescription)"
        }
        // The connected drives' records too, so a later save of theirs
        // doesn't undo it.
        for index in connectedDrives.indices {
            connectedDrives[index].device.hidesSyncSteps =
                store.device(withUUID: connectedDrives[index].device.volumeUUID)?.hidesSyncSteps
        }
    }

    /// Records that a real sync ran to the end (per-file errors allowed).
    func markSyncCompleted() {
        updateConnectedDevice { $0.hasCompletedFirstSync = true }
    }

    /// Edits and saves the connected device's record.
    ///
    /// - Parameter playerWide: The change is to a setting of the whole
    ///   player (firmware, auto-sync, album covers), so it's copied to the
    ///   player's other saved drives too (docs/PLAYERS.md §7.1).
    private func updateConnectedDevice(playerWide: Bool = false, _ change: (inout KnownDevice) -> Void) {
        guard var device = connected?.device else { return }
        change(&device)
        do {
            if playerWide {
                try store.upsertSharingPlayerSettings(device)
            } else {
                try store.upsert(device)
            }
            connected?.device = device
            // A change of firmware changes what the app reads.
            if let profile = device.profile(in: catalog) { connected?.profile = profile }
            if playerWide { reloadOtherConnectedDrives() }
        } catch {
            errorMessage = "Couldn't save the player's settings: \(error.localizedDescription)"
        }
    }

    /// Takes the player's other connected drives' records from the store
    /// again, after a player-wide setting was copied to them.
    private func reloadOtherConnectedDrives() {
        let showing = connected?.device.volumeUUID
        for index in connectedDrives.indices where connectedDrives[index].device.volumeUUID != showing {
            guard let saved = store.device(withUUID: connectedDrives[index].device.volumeUUID) else { continue }
            connectedDrives[index].device = saved
            if let profile = saved.profile(in: catalog) { connectedDrives[index].profile = profile }
        }
    }

    /// Forgets the connected player: every drive of it (built-in memory and
    /// card), connected or not, with their access, settings and saved
    /// contents, as Settings › Your Players does (#203). Nothing on the
    /// drives is changed. They will be offered as new again.
    func forgetConnectedDevice() {
        guard let device = connected?.device else { return }
        var uuids = Set(connectedDrives.map(\.device.volumeUUID))
        if let card = rememberedCards.first(where: { $0.volumeUUIDs.contains(device.volumeUUID) }) {
            uuids.formUnion(card.volumeUUIDs)
        }
        disconnect()
        do {
            try store.forget(uuids: uuids)
        } catch {
            errorMessage = "Couldn't forget the player: \(error.localizedDescription)"
        }
        chosenPlayerID = store.knownDevices.chosenPlayer(chosenPlayerID, afterForgetting: [device.playerID])
        for uuid in uuids {
            contentsStore.remove(volumeUUID: uuid)
            cardContents[uuid] = nil
            if comparedVolumeUUID == uuid { comparedVolumeUUID = nil }
        }
        refresh()
    }

    /// The saved cards for Settings › Your Players, a player's drives in one row.
    var rememberedCards: [RememberedCard] { store.knownDevices.rememberedCards(in: catalog) }

    /// "Connected", "Last synced Dec 26" or "Never synced", for its row
    /// (#409). Connected if any of its drives is mounted, showing or not;
    /// else its drives' latest sync.
    func state(of card: RememberedCard) -> String {
        let isPluggedIn = isConnected(card) || otherKnownVolumes.contains { card.volumeUUIDs.contains($0.uuid ?? "") }
        return PlayerName.state(isConnected: isPluggedIn,
                                lastSynced: card.volumeUUIDs.compactMap { cardContents[$0]?.lastSynced }.max())
    }

    /// `true` while any of the card's drives is connected; it's forgotten
    /// from its own page then, which also lets go of the drive.
    func isConnected(_ card: RememberedCard) -> Bool {
        connectedDrives.contains { card.volumeUUIDs.contains($0.device.volumeUUID) }
    }

    /// Forgets a card that isn't connected: its access, settings and saved
    /// contents, for a sold or lost player. Nothing on the card changes;
    /// the card is offered as new if it connects again.
    ///
    /// - Throws: `DeviceStoreError` or file-system errors; nothing changes then.
    func forget(_ card: RememberedCard) throws {
        guard !isConnected(card) else { return }
        try store.forget(uuids: card.volumeUUIDs)
        chosenPlayerID = store.knownDevices.chosenPlayer(chosenPlayerID, afterForgetting: [card.playerID])
        for uuid in card.volumeUUIDs {
            contentsStore.remove(volumeUUID: uuid)
            cardContents[uuid] = nil
            if comparedVolumeUUID == uuid { comparedVolumeUUID = nil }
        }
        refresh()
    }

    // MARK: - Ejecting

    /// Ejects the connected player card.
    ///
    /// On failure the card stays mounted and the error is shown, as the
    /// app's requirements specify.
    ///
    /// - Returns: `true` if ejected.
    /// - Side effects: Releases sandbox access, then unmounts and ejects.
    @discardableResult
    func eject() async -> Bool {
        let drives = connectedDrives
        guard !drives.isEmpty else { return false }
        isEjecting = true
        defer { isEjecting = false }
        let showing = connected?.device.volumeUUID

        // An open folder can block unmounting, so let the one being read end.
        let listing = listingTask
        stopListingCard()
        await listing?.value

        // Release our access first; an open handle can block unmounting.
        for drive in drives { drive.accessURL?.stopAccessingSecurityScopedResource() }
        // Every connected drive of the player: the player leaves storage
        // mode only once all its drives are unmounted (docs/PLAYERS.md §7.1).
        var failed: [(drive: ConnectedDevice, error: Error)] = []
        for drive in drives {
            do {
                try await FileManager.default.unmountVolume(at: drive.volume.url,
                                                            options: [.allPartitionsAndEjectDisk])
            } catch where !Self.isStillMounted(drive.volume.url) {
                // Gone with the drive ejected before it (the same disk).
            } catch {
                failed.append((drive, error))
            }
        }
        connectedDrives = []
        showingUUID = nil
        for drive in drives { barHold.cardIsGone(drive.device.volumeUUID) }
        clearCardRecord()
        manifestReadGeneration += 1
        guard let firstFailure = failed.first else {
            refresh()
            return true
        }
        // Still mounted: restore access so the user can carry on. Not a new
        // connection, so nothing that runs on connecting (auto-sync, its
        // notification, the firmware question) runs again.
        for (drive, _) in failed {
            connect(device: drive.device, volume: drive.volume, connectedAt: drive.connectedAt)
        }
        if let showing, failed.contains(where: { $0.drive.device.volumeUUID == showing }) {
            showDrive(uuid: showing)
        }
        let names = failed.map { driveName(of: $0.drive) ?? $0.drive.name }
        errorMessage = DriveEjectFailure.message(failedNames: names, driveCount: drives.count,
                                                 drive: PlayerWording.drive(failed.first?.drive.profile),
                                                 detail: firstFailure.error.localizedDescription)
        refresh()
        return false
    }
}

/// Shows the Open panel that grants the sandboxed app access to the card.
enum CardAccessPanel {

    /// Asks the user to select the card's root folder.
    ///
    /// - Parameters:
    ///   - volume: The card to pre-select.
    ///   - yourDrive: The drive for the panel's message, as
    ///     `PlayerWording.yourDrive` says it.
    /// - Returns: The chosen URL with security-scoped access already
    ///   started (the caller must call `stopAccessingSecurityScopedResource`),
    ///   or `nil` if cancelled.
    @MainActor
    static func requestAccess(to volume: VolumeInfo, yourDrive: String) -> URL? {
        let panel = NSOpenPanel()
        panel.message = "Select \(yourDrive) “\(volume.name)” and click Allow Access. QueueSync will only be able to change files on this drive."
        panel.prompt = "Allow Access"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.directoryURL = volume.url
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        _ = url.startAccessingSecurityScopedResource()
        return url
    }
}
