//
//  NotificationManager.swift
//  QueueSync › App
//
//  PURPOSE
//  Shows macOS notifications ("“My Card” Connected", "Sync it now?", "Sync Complete",
//  "Sync needs your review", "Ejected" or "Wasn't ejected",
//  "New Players in QueueSync", "New for Your HiBy R1") and handles their buttons (Sync Now, Eject).
//
//  HOW IT FITS
//  `AutoSyncController` asks this to post notifications, and gets a
//  callback when you click a button. It uses Apple's UserNotifications
//  framework (`UNUserNotificationCenter`).
//
//  SWIFT NOTE
//  The notification center calls its delegate methods on a background
//  thread, so they're marked `nonisolated` and hop to the main actor
//  (`Task { @MainActor in … }`) before touching app state.
//

import Foundation
import UserNotifications

/// Buttons a notification can show.
enum NotificationAction: String {
    case syncNow = "SYNC_NOW"
    case eject = "EJECT"
    case open = "OPEN"
    case verify = "VERIFY"
    /// Cancels the eject an automatic sync is counting down to (#126).
    case stayConnected = "STAY_CONNECTED"
}

/// The player a notification is about, so its buttons act on that player
/// even after another one is shown (#85).
struct NotifiedPlayer: Equatable {
    /// One of the player's drives (`KnownDevice.volumeUUID`).
    let volumeUUID: String
    /// The name the notification shows ("“IPOD”").
    let name: String
}

/// Posts notifications and reports button clicks.
@MainActor
final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {

    /// Called on the main actor when the user clicks a notification or one
    /// of its buttons, with the player it's about, if it names one.
    var onAction: ((NotificationAction, NotifiedPlayer?) -> Void)?

    private enum Key {
        static let volumeUUID = "volumeUUID"
        static let name = "playerName"
    }

    private let center = UNUserNotificationCenter.current()

    /// Category identifiers (which set of buttons a notification shows).
    private enum Category {
        static let connected = "PLAYER_CONNECTED"
        static let finished = "SYNC_FINISHED"
        /// A finished sync that left something to look at in the window.
        static let finishedReview = "SYNC_FINISHED_REVIEW"
        static let review = "SYNC_REVIEW"
        /// A finished automatic sync about to eject (#126).
        static let ejectCountdown = "SYNC_EJECT_COUNTDOWN"
    }

    /// Registers the button sets and becomes the delegate.
    func configure() {
        center.delegate = self
        let sync = UNNotificationAction(identifier: NotificationAction.syncNow.rawValue, title: "Sync Now")
        let eject = UNNotificationAction(identifier: NotificationAction.eject.rawValue, title: "Eject")
        // Verify needs the window (it shows progress and results there).
        let verify = UNNotificationAction(identifier: NotificationAction.verify.rawValue, title: "Verify Files",
                                          options: [.foreground])
        let open = UNNotificationAction(identifier: NotificationAction.open.rawValue, title: "Open QueueSync",
                                        options: [.foreground])
        let stay = UNNotificationAction(identifier: NotificationAction.stayConnected.rawValue, title: "Stay Connected")
        let ejectNow = UNNotificationAction(identifier: NotificationAction.eject.rawValue, title: "Eject Now")
        center.setNotificationCategories([
            UNNotificationCategory(identifier: Category.ejectCountdown, actions: [stay, ejectNow], intentIdentifiers: []),
            UNNotificationCategory(identifier: Category.connected, actions: [sync], intentIdentifiers: []),
            UNNotificationCategory(identifier: Category.finished, actions: [eject, verify], intentIdentifiers: []),
            UNNotificationCategory(identifier: Category.finishedReview, actions: [open, eject, verify],
                                   intentIdentifiers: []),
            UNNotificationCategory(identifier: Category.review, actions: [open], intentIdentifiers: []),
        ])
    }

    /// Asks macOS for permission to show notifications (once; macOS
    /// remembers the answer).
    func requestPermission() async {
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
    }

    /// `true` if a notification would actually appear on screen: allowed
    /// for QueueSync, with a banner or persistent style (not None) in
    /// System Settings › Notifications.
    func canShowAlerts() async -> Bool {
        let settings = await center.notificationSettings()
        let allowed = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
        return allowed && settings.alertSetting == .enabled && settings.alertStyle != .none
    }

    // MARK: - Posting

    /// "Your player is connected. Sync now?"
    func postConnected(_ player: NotifiedPlayer) {
        post(title: "“\(player.name)” Connected", body: "Sync it now?",
             category: Category.connected, id: "connected", player: player)
    }

    /// A finished (or failed) automatic sync.
    ///
    /// - Parameters:
    ///   - subtitle: The player's name on a line of its own, for a title
    ///     that doesn't have it (#302).
    ///   - offerOpen: Adds an Open QueueSync button, for a sync that
    ///     left something to review (files on the card not in your library).
    func postFinished(title: String, subtitle: String? = nil, body: String, offerEject: Bool, offerOpen: Bool = false,
                      player: NotifiedPlayer? = nil) {
        let category = !offerEject ? Category.review : offerOpen ? Category.finishedReview : Category.finished
        post(title: title, subtitle: subtitle, body: body, category: category, id: "finished", player: player)
    }

    /// A clean automatic sync is about to eject the player: Stay Connected
    /// or Eject Now (#126). The notification saying how it ended replaces
    /// this one.
    func postEjectCountdown(title: String, subtitle: String?, body: String, player: NotifiedPlayer) {
        post(title: title, subtitle: subtitle, body: body, category: Category.ejectCountdown, id: "finished", player: player)
    }

    /// A short note with no buttons but Open QueueSync, e.g. why a
    /// notification's button did nothing.
    func postNote(title: String, body: String) {
        post(title: title, body: body, category: Category.review, id: "note")
    }

    /// An eject worked while the main window wasn't there to show it.
    func postEjected(deviceName: String, message: String) {
        post(title: "“\(deviceName)” Ejected", body: message,
             category: Category.review, id: "eject")
    }

    /// An eject failed while the main window couldn't show why.
    func postEjectFailed(deviceName: String, message: String) {
        post(title: "“\(deviceName)” Wasn't Ejected", body: message,
             category: Category.review, id: "eject")
    }

    /// A drive that looks like a player needs setting up.
    func postNewDevice(name: String) {
        post(title: "Set Up Your Player?", body: "“\(name)” connected. Open QueueSync to set it up.",
             category: Category.review, id: "newDevice")
    }

    /// A new player list added players (#384, `PlayerListNews`).
    func postPlayersAdded(title: String, body: String) {
        post(title: title, body: body, category: Category.review, id: "playersAdded")
    }

    /// A new player list added audiobooks, podcasts or photos to the user's
    /// players (#384, `PlayerListNews`). Its own ID: one list can bring both,
    /// and neither replaces the other.
    func postPlayersGained(title: String, body: String) {
        post(title: title, body: body, category: Category.review, id: "playersGained")
    }

#if FIRMWARE_INSTALL

    /// A new firmware release is available.
    /// A firmware question or new release, about the player it names.
    ///
    /// - Parameter firmwareKey: For a new release (#84), the firmware's
    ///   `updateKey`, so two firmwares' releases don't replace each other.
    func postFirmware(title: String, body: String, player: NotifiedPlayer, firmwareKey: String? = nil) {
        post(title: title, body: body, category: Category.review,
             id: firmwareKey.map { "firmware-\($0)" } ?? "firmware", player: player)
    }

#endif

    /// An automatic sync stopped and is waiting for review.
    ///
    /// - Parameter othersFirst: Other players are syncing first, so it
    ///   waits for you until they're done (#99).
    func postNeedsReview(reasons: [String], player: NotifiedPlayer? = nil, othersFirst: Bool = false) {
        let waits = othersFirst ? " It waits for you while the other players sync." : ""
        post(title: "Sync Needs Your Review", subtitle: player?.name, body: reasons.joined(separator: " ") + waits,
             category: Category.review, id: "review", player: player)
    }

    private func post(title: String, subtitle: String? = nil, body: String, category: String, id: String,
                      player: NotifiedPlayer? = nil) {
        let content = UNMutableNotificationContent()
        content.title = title
        if let subtitle { content.subtitle = subtitle }
        content.body = body
        content.categoryIdentifier = category
        content.sound = .default
        if let player {
            content.userInfo = [Key.volumeUUID: player.volumeUUID, Key.name: player.name]
        }
        // Reusing the identifier replaces an older notification of the same
        // kind, for the same player: one player's doesn't replace another's.
        let identifier = player.map { "\(id)-\($0.volumeUUID)" } ?? id
        center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: nil))
    }

    // MARK: - Delegate

    /// Show notifications even while the app is in front.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    /// A notification or one of its buttons was clicked.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        let identifier = response.actionIdentifier
        let info = response.notification.request.content.userInfo
        let uuid = info[Key.volumeUUID] as? String
        let name = info[Key.name] as? String
        await MainActor.run {
            let player = uuid.map { NotifiedPlayer(volumeUUID: $0, name: name ?? "Your player") }
            if let action = NotificationAction(rawValue: identifier) {
                onAction?(action, player)
            } else if identifier == UNNotificationDefaultActionIdentifier {
                // Clicking the notification itself just opens the app; only
                // the explicit "Sync Now" button starts a sync.
                onAction?(.open, player)
            }
        }
    }
}
