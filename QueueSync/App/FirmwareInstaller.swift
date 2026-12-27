//
//  FirmwareInstaller.swift
//  QueueSync › App
//
//  PURPOSE
//  Puts Q2 Pod or Shanling stock firmware on the Q2's card, ready for the
//  Q2 to install, when you ask:
//    1. Q2 Pod: find the latest release on GitHub (`FirmwareSources`).
//       Stock: use the copy saved on the Mac (`SavedStockFirmware`), or a
//       file you downloaded from Shanling's page and chose,
//    2. download Q2 Pod to a temp folder on the Mac,
//    3. take `update.tar` out of Shanling's zip,
//    4. check it: GitHub's checksum for Q2 Pod, then really Shanling Q2
//       firmware and the kind you picked (`FirmwareImage`; a HiBy OTA
//       update is confirmed by that checksum, as it carries no version),
//    5. check there's room on the card (the Q2 unpacks it beside itself),
//    6. copy it to the card root as `update.tar` and check the copy
//       (`CardFileSystem.placeFirmwareUpdate`),
//    7. remember it's waiting, so next time the card connects QueueSync asks
//       whether the update finished.
//  Every stock file that passes step 4 is also saved on the Mac, so going
//  back to stock doesn't depend on Shanling's page.
//
//  STOCK FIRST
//  Before Q2 Pod goes on the card with no stock copy saved, the sheet
//  explains why to get Shanling's file first and lets you choose it (it's
//  checked and saved, not put on the card). You can skip it, with a
//  warning that you may not be able to go back, and turn the question off
//  for that player ("Don't ask again"). It's asked here, where you leave
//  stock, not at setup (#94). Where the definition gives a fixed file to
//  download (the R1's stock 1.6, `FirmwareSource.directDownload`),
//  `downloadStock()` fetches it, checks its size and checksum, and saves
//  it in one click (#93); otherwise you choose a file you downloaded
//  (`saveStock(file:)`), which also works as a fallback.
//  The Q2 does the update itself (System Update → TF card update). QueueSync
//  never changes the firmware on the device.
//
//  HOW IT FITS
//  Owned by `AutoSyncController`. Drives `FirmwareInstallSheet` and
//  `FirmwareFinishedSheet`. Card writes go through `PathGuard` like every
//  other change.
//
//  BUILDS
//  Only in builds that set FIRMWARE_INSTALL (every build does; the switch
//  is there so firmware installs can be turned off).
//

import Foundation
import Observation

#if FIRMWARE_INSTALL

/// UI state and work for installing firmware.
@MainActor
@Observable
final class FirmwareInstaller {

    /// What the install sheet shows.
    enum Step: Equatable {
        /// Pick which firmware.
        case choosing
        /// Before Q2 Pod: get stock firmware first, or skip.
        case stockFirst
        /// Working; the text says on what, with a fraction when known.
        case working(String, fraction: Double?)
        /// The file is on the card; show the steps for the Q2.
        case placed(FirmwareImageInfo)
        /// Something went wrong; the message says what.
        case failed(String)
    }

    /// Whether we found a download for a firmware.
    enum OfferState: Equatable {
        case loading
        case ready(FirmwareOffer)
        case unavailable(String)
    }

    // MARK: State the UI reads

    /// Whether the install sheet is open.
    var isPresentingSheet = false

    /// Whether the "Did the update finish?" sheet is open.
    var isAskingAboutPending = false

    /// The player the sheet installs on (the connected one).
    private(set) var playerID: PlayerID?

    /// The firmwares QueueSync can install on that player.
    var firmwares: [InstallableFirmware] { playerID.map(InstallableFirmware.all(for:)) ?? [] }

    /// The player's stock firmware, if QueueSync installs it.
    var stockFirmware: InstallableFirmware? { firmwares.first { $0.source.isStock } }

    /// The firmware with a release feed, whose latest release is offered.
    var releaseFirmware: InstallableFirmware? { firmwares.first { $0.source.updateCheck != nil } }

    /// The firmware picked in the sheet.
    var targetID: FirmwareID?

    /// The firmware picked in the sheet, from the player's definition.
    var target: InstallableFirmware? { firmwares.first { $0.id == targetID } }

    /// Where the install has got to.
    private(set) var step: Step = .choosing

    /// The latest release of `releaseFirmware`.
    private(set) var releaseOffer: OfferState = .loading

    /// The stock firmware saved on the Mac, by player.
    private(set) var savedStocks: [PlayerID: SavedStockFirmwareRecord] = [:]

    /// A problem saving a stock file the user chose.
    private(set) var stockSaveError: String?

    /// `true` while downloading, checking and saving a stock file.
    private(set) var isSavingStock = false

    /// How far a stock download has got (0–1), while one runs; `nil` when
    /// not downloading or the size isn't known.
    private(set) var stockDownloadFraction: Double?

    /// `true` while downloading or copying (the sheet can't be closed,
    /// and syncing waits).
    var isBusy: Bool {
        if case .working = step { return true }
        return false
    }

    /// Called after the "Did the update finish?" question is answered, so
    /// the normal "when this Q2 connects" behaviour can carry on.
    @ObservationIgnored var onPendingQuestionAnswered: (() -> Void)?

    // MARK: Private

    private let devices: DeviceMonitor
    private var work: Task<Void, Never>?
    /// A stock download or save in progress (cancelled when the sheet closes).
    private var stockWork: Task<Void, Never>?
    private let savedStockStore: SavedStockFirmware

    /// The install waiting on the stock-first step, and its firmware.
    private var afterStockFirst: (source: Source, firmware: InstallableFirmware)?

    /// Space the Q2's updater needs beyond the file itself: it unpacks the
    /// tar beside itself, so twice the file, plus 64 MB (as Q2 Pod's own
    /// Network update requires).
    static let extraSpace: Int64 = 64 * 1024 * 1024

    init(devices: DeviceMonitor, savedStockStore: SavedStockFirmware = SavedStockFirmware()) {
        self.devices = devices
        self.savedStockStore = savedStockStore
        savedStocks = savedStockStore.records()
    }

    // MARK: - Opening

    /// Opens the install sheet and looks up the latest versions.
    ///
    /// - Parameter kind: The firmware to pre-select; by default the one the
    ///   Q2 runs now (as saved for it), since updating is more common than
    ///   switching. Switching is one click on the other tab.
    func present(selecting kind: FirmwareID? = nil) {
        guard !isBusy else { isPresentingSheet = true; return }
        guard let connected = devices.connected else { return }
        playerID = connected.profile.playerID
        targetID = kind ?? InstallableFirmware(profile: connected.profile)?.id ?? releaseFirmware?.id ?? firmwares.first?.id
        step = .choosing
        afterStockFirst = nil
        stockSaveError = nil
        savedStocks = savedStockStore.records()
        isPresentingSheet = true
        Task { await loadOffers() }
    }

    /// Closes the sheet (only when not working).
    func close() {
        guard !isBusy else { return }
        stockWork?.cancel()
        isPresentingSheet = false
        step = .choosing
        afterStockFirst = nil
    }

    /// Goes back to choosing after a failure.
    func startOver() {
        guard !isBusy else { return }
        step = .choosing
        afterStockFirst = nil
        Task { await loadOffers() }
    }

    /// Looks up the latest release of the firmware with a release feed.
    /// (Stock firmware isn't looked up: see `FirmwareSources`.)
    func loadOffers() async {
        releaseOffer = .loading
        guard let firmware = releaseFirmware else {
            releaseOffer = .unavailable("This firmware has no release to download.")
            return
        }
        releaseOffer = await Self.findRelease(of: firmware)
    }

    private nonisolated static func findRelease(of firmware: InstallableFirmware) async -> OfferState {
        do {
            return .ready(try await FirmwareSources.latestOffer(for: firmware))
        } catch {
            return .unavailable(error.localizedDescription)
        }
    }

    // MARK: - Installing

    /// Where the firmware comes from.
    private enum Source {
        case offer(FirmwareOffer)
        case file(URL)
        case savedStock
    }

    /// Q2 Pod: downloads the latest release. Stock: uses the saved copy.
    /// Either way, puts it on the card.
    func installSelected() {
        guard let target else { return }
        if target.source.isStock {
            guard savedStock(for: target.playerID) != nil else { return }
            begin(.savedStock)
        } else if case .ready(let offer) = releaseOffer, offer.firmware == target {
            begin(.offer(offer))
        }
    }

    /// Puts a firmware file the user chose (a zip or an `update.tar`) on
    /// the card. It must be the firmware picked in the sheet.
    func install(file: URL) {
        begin(.file(file))
    }

    /// Starts, or first shows the stock-first step for Q2 Pod when no
    /// stock copy is saved (unless it's turned off for this Q2).
    private func begin(_ source: Source) {
        guard let target else { return }
        if !target.source.isStock, stockFirmware != nil, savedStockForPlayer == nil,
           devices.connected?.device.asksForStockFirmware ?? true {
            afterStockFirst = (source, target)
            stockSaveError = nil
            step = .stockFirst
            return
        }
        start(source, expecting: target)
    }

    /// The saved stock copy, if it's this player's.
    var savedStockForPlayer: SavedStockFirmwareRecord? {
        playerID.flatMap(savedStock(for:))
    }

    /// `player`'s saved stock copy, if any.
    func savedStock(for player: PlayerID) -> SavedStockFirmwareRecord? {
        savedStocks[player]
    }

    // MARK: - Stock first

    /// Checks a stock file the user chose (in the stock-first step) and
    /// saves it on the Mac for the sheet's player. Nothing goes on the card.
    ///
    /// - Parameter file: A zip or firmware file the user chose.
    func saveStock(file: URL) {
        guard !isSavingStock, let player = playerID else { return }
        isSavingStock = true
        stockSaveError = nil
        let store = savedStockStore
        stockWork = Task {
            defer { isSavingStock = false }
            do {
                let record = try await Self.checkAndSaveStock(file, for: player, in: store)
                savedStocks[record.image.playerID] = record
            } catch {
                stockSaveError = error.localizedDescription
            }
        }
    }

    /// The stock file QueueSync can download itself for the sheet's
    /// player, if its definition gives one (the R1's stock 1.6).
    var stockDirectDownload: FirmwareSource.KnownFile? {
        stockFirmware?.source.directDownload
    }

    /// Downloads the player's stock file from its definition's link,
    /// checks its size and checksum, and saves it on the Mac (#93).
    /// Nothing goes on the card.
    ///
    /// - Side effects: Network access; a temp file, removed afterwards.
    ///   Problems go to `stockSaveError`.
    func downloadStock() {
        guard !isSavingStock, let player = playerID, let known = stockDirectDownload, let url = known.url else { return }
        isSavingStock = true
        stockSaveError = nil
        stockDownloadFraction = 0
        let store = savedStockStore
        stockWork = Task {
            defer {
                isSavingStock = false
                stockDownloadFraction = nil
            }
            let folder = FileManager.default.temporaryDirectory
                .appending(path: "QueueSync-Firmware-\(UUID().uuidString)", directoryHint: .isDirectory)
            defer { try? FileManager.default.removeItem(at: folder) }
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let file = folder.appending(path: stockFirmware?.source.image.fileName ?? url.lastPathComponent)
                try await FileDownloader.download(url, to: file, onProgress: stockProgressReporter(total: known.size))
                stockDownloadFraction = nil
                try FirmwareImage.checkDownloadedSize(of: file, against: known)
                let record = try await Self.checkAndSaveStock(file, for: player, in: store)
                savedStocks[record.image.playerID] = record
            } catch is CancellationError {
                // Closed the sheet: nothing saved, nothing to say.
            } catch {
                stockSaveError = error.localizedDescription
            }
        }
    }

    /// Goes on with the Q2 Pod install, with stock saved or skipped.
    ///
    /// - Parameter dontAskAgain: Skipped with "Don't ask again for this
    ///   Q2": the step won't come back for this Q2.
    func continueAfterStockFirst(dontAskAgain: Bool = false) {
        guard case .stockFirst = step, let waiting = afterStockFirst else { return }
        if dontAskAgain { devices.setAsksForStockFirmware(false) }
        afterStockFirst = nil
        start(waiting.source, expecting: waiting.firmware)
    }

    /// Takes `update.tar` out of a zip if needed, checks it's stock, and
    /// saves it.
    @concurrent
    private nonisolated static func checkAndSaveStock(_ chosen: URL, for player: PlayerID,
                                                      in store: SavedStockFirmware) async throws -> SavedStockFirmwareRecord {
        let firmwares = InstallableFirmware.all(for: player)
        guard let stock = firmwares.first(where: { $0.source.isStock }) else { throw FirmwareImageError.nothingToCheck }
        let workFolder = FileManager.default.temporaryDirectory
            .appending(path: "QueueSync-Firmware-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: workFolder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: workFolder) }
        var file = chosen
        if try isZip(file) {
            let tar = workFolder.appending(path: stock.source.image.fileName)
            try ZipExtractor.extract(fileNamed: stock.source.image.fileName, from: file, to: tar)
            file = tar
        }
        let checksum = try FirmwareImage.sha256(of: file)
        let image = try FirmwareImage.inspect(file, among: firmwares, sha256: checksum)
        guard image.isStock else {
            throw FirmwareImageError.unexpectedFirmware(expected: stock.name, found: image.firmware?.name ?? "\(image.firmwareID)")
        }
        return try store.save(file, image: image, sha256: checksum)
    }

    // MARK: - Saved stock firmware

    /// Deletes a player's stock firmware saved on the Mac.
    func deleteSavedStock(for player: PlayerID) {
        do {
            try savedStockStore.delete(for: player)
        } catch {
            devices.errorMessage = "Couldn't delete the saved stock firmware: \(error.localizedDescription)"
        }
        savedStocks[player] = savedStockStore.record(for: player)
    }

    /// A player's saved stock firmware file, for Show in Finder.
    func savedStockFileURL(for player: PlayerID) -> URL? {
        savedStock(for: player) == nil ? nil : savedStockStore.fileURL(for: player)
    }

    /// Stops a download or copy in progress.
    func cancel() {
        work?.cancel()
    }

    private func start(_ source: Source, expecting kind: InstallableFirmware) {
        guard !isBusy, let connected = devices.connected else { return }
        guard let cardRoot = connected.accessURL else {
            step = .failed(connected.accessProblem ?? "QueueSync doesn't have access to the card.")
            return
        }
        // Before the download; `CardFileSystem` refuses it too (#388).
        do {
            try Q2SyncCard.check(cardRoot: cardRoot, profile: connected.profile)
        } catch {
            step = .failed(error.localizedDescription)
            return
        }
        work = Task {
            do {
                let image = try await run(source, expecting: kind, connected: connected, cardRoot: cardRoot)
                devices.setPendingFirmwareInstall(PendingFirmwareInstall(image: image, placedAt: .now))
                devices.reloadCardInfo()
                step = .placed(image)
            } catch is CancellationError {
                // The page adds "Nothing was put on the card." itself.
                step = .failed("Cancelled.")
            } catch {
                step = .failed(error.localizedDescription)
            }
        }
    }

    /// The whole pipeline (see the file header).
    private func run(_ source: Source, expecting kind: InstallableFirmware,
                     connected: ConnectedDevice, cardRoot: URL) async throws -> FirmwareImageInfo {
        let workFolder = FileManager.default.temporaryDirectory
            .appending(path: "QueueSync-Firmware-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: workFolder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: workFolder) }

        // 1–2. Get the file onto the Mac.
        var file: URL
        var expectedSHA256: String?
        // Releases whose digest confirms a file that carries no version
        // (a HiBy OTA update).
        var offers: [FirmwareOffer] = []
        switch source {
        case .savedStock:
            step = .working("Checking the saved firmware…", fraction: nil)
            file = try await Self.verifiedSavedStock(savedStockStore, for: kind.playerID)
            expectedSHA256 = savedStock(for: kind.playerID)?.sha256
        case .offer(let offer):
            expectedSHA256 = offer.expectedSHA256
            offers = [offer]
            file = workFolder.appending(path: kind.source.image.fileName)
            step = .working("Downloading \(offer.displayName)…", fraction: 0)
            let progress = progressReporter(title: "Downloading \(offer.displayName)…", total: offer.expectedSize)
            try await FileDownloader.download(offer.downloadURL, to: file) { written, expected in
                progress(written, expected)
            }
        case .file(let chosen):
            file = chosen
            if case .ready(let offer) = releaseOffer { offers = [offer] }
        }

        // 3. Take update.tar out of a zip.
        if try Self.isZip(file) {
            step = .working("Unpacking…", fraction: nil)
            let tar = workFolder.appending(path: kind.source.image.fileName)
            try await Self.extract(zip: file, fileNamed: kind.source.image.fileName, to: tar)
            file = tar
        }

        // 4. Is it what we think it is?
        // The checksum comes first: an OTA update is confirmed by it.
        step = .working("Checking the firmware…", fraction: nil)
        let checksum = try await Self.checksum(of: file)
        if let expectedSHA256, checksum != expectedSHA256 { throw FirmwareImageError.checksumMismatch }
        let image = try await Self.inspect(file, among: InstallableFirmware.all(for: kind.playerID),
                                           sha256: checksum, offers: offers)
        guard image.firmwareID == kind.id else {
            throw FirmwareImageError.unexpectedFirmware(expected: kind.name, found: image.firmware?.name ?? "\(image.firmwareID)")
        }

        // Keep stock firmware on the Mac for the way back. Not being able
        // to save it doesn't stop the install.
        if image.isStock {
            if let record = try? await Self.saveStock(file, image: image, sha256: checksum, in: savedStockStore) {
                savedStocks[record.image.playerID] = record
            }
        }

        // 5–6. Room on the card, then copy and check the copy.
        let pathGuard = try PathGuard(cardRoot: cardRoot, expectedVolumeUUID: connected.device.volumeUUID,
                                      profile: connected.profile)
        let fileSystem = CardFileSystem(pathGuard: pathGuard)
        let existing = Int64(fileSystem.firmwareUpdateFileSize() ?? 0)
        let free = VolumeInfo.read(at: cardRoot)?.availableCapacity ?? connected.volume.availableCapacity ?? 0
        let needed = 2 * image.size + Self.extraSpace
        if free + existing < needed {
            let short = FirmwareWording.sizeText(needed - free - existing)
            throw InstallError.notEnoughSpace(short, player: connected.profile.playerShortName)
        }
        let title = "Copying to “\(connected.device.name)”…"
        step = .working(title, fraction: 0)
        let progress = progressReporter(title: title, total: 2 * image.size) // copy, then read back
        try await Self.place(file, sha256: checksum, on: fileSystem, progress: progress)
        return image
    }

    /// Makes a thread-safe progress callback that updates `step`.
    /// `cumulative` callers pass running totals; chunk callers pass sizes.
    /// Reports a stock download's progress in `stockDownloadFraction`,
    /// ignoring reports that arrive once the download is done (`nil`).
    private func stockProgressReporter(total: Int64) -> @Sendable (Int64, Int64?) -> Void {
        { [weak self] value, expected in
            let total = expected ?? total
            Task { @MainActor in
                guard let self, self.stockDownloadFraction != nil else { return }
                self.stockDownloadFraction = min(1, Double(value) / Double(max(total, 1)))
            }
        }
    }

    private func progressReporter(title: String, total: Int64?) -> @Sendable (Int64, Int64?) -> Void {
        { [weak self] value, expected in
            let total = expected ?? total
            Task { @MainActor in
                guard let self, case .working = self.step else { return }
                self.step = .working(title, fraction: total.map { min(1, Double(value) / Double(max($0, 1))) })
            }
        }
    }

    // MARK: Background work

    /// `true` if a file starts with a zip signature.
    private nonisolated static func isZip(_ url: URL) throws -> Bool {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        return try handle.read(upToCount: 4) == Data([0x50, 0x4B, 0x03, 0x04])
    }

    @concurrent
    private nonisolated static func extract(zip: URL, fileNamed name: String, to tar: URL) async throws {
        try ZipExtractor.extract(fileNamed: name, from: zip, to: tar)
    }

    @concurrent
    private nonisolated static func verifiedSavedStock(_ store: SavedStockFirmware, for player: PlayerID) async throws -> URL {
        try store.verifiedFile(for: player).url
    }

    @concurrent
    private nonisolated static func saveStock(_ file: URL, image: FirmwareImageInfo, sha256: String,
                                              in store: SavedStockFirmware) async throws -> SavedStockFirmwareRecord {
        try store.save(file, image: image, sha256: sha256)
    }

    @concurrent
    private nonisolated static func checksum(of file: URL) async throws -> String {
        try FirmwareImage.sha256(of: file)
    }

    /// Off the main actor: an OTA update is read whole.
    @concurrent
    private nonisolated static func inspect(_ file: URL, among firmwares: [InstallableFirmware], sha256: String,
                                            offers: [FirmwareOffer]) async throws -> FirmwareImageInfo {
        try FirmwareImage.inspect(file, among: firmwares, sha256: sha256, offers: offers)
    }

    @concurrent
    private nonisolated static func place(_ file: URL, sha256: String, on fileSystem: CardFileSystem,
                                          progress: @escaping @Sendable (Int64, Int64?) -> Void) async throws {
        var done: Int64 = 0
        try fileSystem.placeFirmwareUpdate(from: file, expectedSHA256: sha256) { bytes in
            done += Int64(bytes)
            progress(done, nil)
        }
    }

    // MARK: - After the update

    /// Which plugged-in players were already asked (#101).
    private var pendingQuestion = PendingFirmwareQuestion()

    /// A player was plugged in: it's asked again when it shows.
    func playerPluggedIn(_ playerKey: String) {
        pendingQuestion.pluggedIn(playerKey)
    }

    /// Called when the card connects or is switched to: asks about firmware
    /// placed during an EARLIER connection (not this one), if any, once per
    /// plug-in. Switching back to it after "Not Yet" doesn't ask again
    /// (#101); General tab's Mark as Installed still works.
    ///
    /// - Returns: `true` if the question is being asked.
    /// `true` if `askAboutPendingIfNeeded` would ask now, without asking.
    func wouldAskAboutPending(for connected: ConnectedDevice) -> Bool {
        guard let pending = connected.device.pendingFirmwareInstall else { return false }
        return pending.placedAt < connected.connectedAt && pendingQuestion.wouldAsk(connected.device.playerKey)
    }

    func askAboutPendingIfNeeded(for connected: ConnectedDevice) -> Bool {
        guard let pending = connected.device.pendingFirmwareInstall,
              pending.placedAt < connected.connectedAt,
              pendingQuestion.shouldAsk(connected.device.playerKey) else { return false }
        isAskingAboutPending = true
        return true
    }

    /// The size of `update.tar` on the connected card, if any.
    func firmwareFileOnCard() -> UInt64? {
        fileSystemForConnectedCard()?.firmwareUpdateFileSize()
    }

    /// The user's answer to "Did the update finish?".
    enum PendingAnswer {
        /// Yes: switch the Q2 to the new firmware.
        case finished(removeFile: Bool)
        /// Not yet: ask again the next time it's plugged in.
        case notYet
        /// Don't install it: remove `update.tar` and forget it.
        case cancelUpdate
    }

    /// Acts on the answer to the question asked on connecting, then lets
    /// the normal connect behaviour (auto-sync) carry on.
    func answerPendingQuestion(_ answer: PendingAnswer) {
        switch answer {
        case .finished(let removeFile): markPendingInstalled(removeFile: removeFile)
        case .notYet: break
        case .cancelUpdate: cancelPending()
        }
        isAskingAboutPending = false
        onPendingQuestionAnswered?()
    }

    /// Switches the Q2 to the pending firmware (from the question or the
    /// General tab's "Mark as Installed").
    func markPendingInstalled(removeFile: Bool) {
        devices.completePendingFirmwareInstall()
        if removeFile { removeFirmwareFile() }
    }

    /// Removes the pending `update.tar` from the card and forgets it.
    func cancelPending() {
        removeFirmwareFile()
        devices.setPendingFirmwareInstall(nil)
    }

    /// Removes `update.tar` from the connected card.
    private func removeFirmwareFile() {
        do {
            try fileSystemForConnectedCard()?.removeFirmwareUpdate()
            devices.reloadCardInfo()
        } catch {
            let fileName = devices.connected.map { FirmwareWording(profile: $0.profile).fileName } ?? "the firmware file"
            devices.errorMessage = "Couldn't remove \(fileName) from the card: \(error.localizedDescription)"
        }
    }

    private func fileSystemForConnectedCard() -> CardFileSystem? {
        guard let connected = devices.connected, let root = connected.accessURL,
              let pathGuard = try? PathGuard(cardRoot: root, expectedVolumeUUID: connected.device.volumeUUID,
                                             profile: connected.profile) else { return nil }
        return CardFileSystem(pathGuard: pathGuard)
    }
}

/// Problems installing, beyond file and download errors.
enum InstallError: LocalizedError, Equatable {
    case notEnoughSpace(String, player: String)

    var errorDescription: String? {
        switch self {
        case .notEnoughSpace(let amount, let player):
            return "The card needs \(amount) more free space. The \(player) unpacks the firmware next to itself, so it needs room for about twice the file. Free up some space and try again."
        }
    }
}

#endif
