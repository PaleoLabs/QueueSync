# QueueSync — Code Guide and Runbook

This guide explains how QueueSync is built: its architecture, how a sync flows,
what every major type does, how device profiles work, the safety design, and
how to build, test and troubleshoot it. It's written for someone new to Swift
and SwiftUI; each source file also starts with a header comment and every type
and function has a `///` doc comment.

> **The rule behind every design decision:** QueueSync is strictly **read-only**
> toward your Apple Music library and its media files. The worst acceptable
> failure is a bad sync to the card, which you can fix by syncing again.

> **Issue numbers:** QueueSync began as a fork of Q2 Sync 0.5.0. A bare
> number such as "#90" in this guide, a code comment or a CHANGELOG entry
> from 0.5.0 or earlier is a Q2 Sync issue, not a QueueSync one.

---

## Contents

1. [Architecture overview](#1-architecture-overview)
2. [How a sync flows, step by step](#2-how-a-sync-flows-step-by-step)
3. [Major types and functions](#3-major-types-and-functions)
4. [Players and profiles (and adding a player)](#4-players-and-profiles-and-adding-a-player)
5. [Safety design](#5-safety-design)
6. [Build, run and test](#6-build-run-and-test)
7. [Where logs, settings and data live](#7-where-logs-settings-and-data-live)
8. [Troubleshooting](#8-troubleshooting)

---

## 1. Architecture overview

The project has two halves:

- **Core** (`QueueSync/Core`) holds all the logic and has **no UI code**. It's
  compiled into the app *and* into a Swift package (`Package.swift`) so it can
  be unit-tested with `swift test`.
- **App + Views** (`QueueSync/App`, `QueueSync/Views`) hold the SwiftUI interface
  and the glue that connects it to macOS: disk notifications, notifications,
  the menu bar, the Dock icon and the login item.

```mermaid
flowchart TB
    subgraph Mac["Your Mac (read-only)"]
        Music[(Apple Music library<br/>+ media folder)]
    end

    subgraph Core["Core (UI-free, unit-tested)"]
        direction TB
        Lib["Library<br/>ITunesLibrarySource · LibraryHealthCheck"]
        Models["Models<br/>Track · Playlist · LibrarySnapshot · SyncSelection"]
        Dev["Device<br/>DeviceProfile · ReservedItemRules · VolumeInfo<br/>DeviceStore · FirmwareUpdates"]
        Engine["SyncEngine<br/>SelectionResolver · SyncPlanner · SyncSafety<br/>SyncExecutor · PlaylistWriter · CardOnlyFiles<br/>CapacityEstimate · AutoSyncPolicy"]
        Guard["PathGuard + CardFileSystem<br/>(the only code that changes the card)"]
    end

    subgraph App["App + Views (SwiftUI)"]
        Models2["LibraryModel · DeviceMonitor · SyncCoordinator<br/>AutoSyncController · FirmwareModel · NotificationManager"]
        UI["RootView · DeviceView · DeviceMusicView · SyncSheet<br/>CapacityBarView · MenuBarContent · Settings"]
    end

    Card[(Q2's microSD card)]

    Music -- "ITLibrary (read)" --> Lib
    Lib --> Models
    Models --> Engine
    Dev --> Engine
    Engine --> Guard
    Guard -- "approved writes only" --> Card
    Models2 --> Engine
    UI --> Models2
```

### Folder structure

| Folder | What's in it |
| --- | --- |
| `QueueSync/Core/Models` | Plain values: `Track` (`SongFileFacts`: its file's own size and date), `Playlist`, `LibrarySnapshot`, `SyncSelection` |
| `QueueSync/Core/Library` | Reading Apple Music: `LibrarySource`, `ITunesLibrarySource` (also `LibraryArtworkReader`, which reads album artwork for covers, read-only), `FixtureLibrarySource`, `LibraryHealthCheck`; `ContentHealthCheck.swift` (`AudiobookHealthCheck`, `PodcastHealthCheck`, `PhotoHealthCheck`, `ReadTimeWording`) |
| `QueueSync/Core/Players` | Player definitions (docs/PLAYERS.md): `PlayerDefinition` and its Codable, `BuiltInPlayers` (the built-in players: the entries of the bundled `BuiltInPlayers.json`, read by `BuiltInPlayerCatalog`; `BuiltInPlayers.swift` holds only their ID constants and `static let` look-ups by ID, #55. The Q2, the HiBy R1, Rockbox on the Sansa Clip+ and Clip Zip: the first players with two drives, and Rockbox on the iPod 5th generation (`iPodVideo`: one drive, `keepsFirmwarePartition`, iTunes' `iPod_Control` reserved), Rockbox on the HiFi Walker H2 / Surfans F20 (`hifiWalkerH2`, #29/#35: the Eros Q's hardware, one definition for its five names, one drive: the card, which Rockbox names "Internal Storage"; its stock firmware, `h2Stock` (#54), is music only, so its covers and playlists sit in the Rockbox firmware's `features`, not `baseFeatures`), the Innioasis Y1 on stock (`innioasisY1`, #30: no USB signature, so only chosen by hand; music, audiobooks, podcasts in `Audiobooks` with the books (#184, see `SharedSpokenFolder`), and photos in `Photos` at 960 × 720 for its Photo App, #185), the Innioasis Y2 on stock (`innioasisY2`, #31: the Y1's music app, so the same minimal definition; two drives since #58, Built-in at `/storage/sdcard0` and Card at `/storage/sdcard1`, with no recognition hints, as the Plenue D2's, since no drive names are known), the Snowsky Echo Mini on stock (`snowskyEchoMini`, #33: the same minimal shape; card only, music in MP3, AAC and WAV, covers embedded in the songs (`style: embedded`, #111), playlists off until its M3U format is known), the Snowsky Echo and Disc on stock (`snowskyEcho`, `snowskyDisc`, #37: the Echo Mini's shape; the Disc adds a 600 px `folder.jpg` and reserves `Playlists`), the Snowsky Echo Nano on stock (`snowskyEchoNano`, #79: the Echo's shape with no covers, its screen being a tiny OLED), the Fosi Audio DAP Neo on stock (`fosiDAPNeo`, firmware `fosiStock`, #32: the Echo Mini's shape; card only, as DAP Sys holds only firmware; FAT32 only, from Fosi's FAQ; no playlist files on stock), Sony's Walkmans before Android on stock (`sonyWalkman`, firmware `sonyWalkmanStock`, #39 and #76: the NW-A30/A40/A50 series, ZX300 and WM1A/WM1Z in one definition; two drives, Built-in matched by the volume name `WALKMAN` and the Card by elimination; music in `MUSIC`, covers inside the songs, `LEARNING` reserved; M3U off until an owner's report), Sony's NW-E390 series on stock (`sonyWalkmanE390`, firmware `sonyWalkmanE390Stock`, #78: one drive with the `disk` role and the word "Walkman", known by the volume name `WALKMAN`; MP3, AAC and WAV in `MUSIC` with the first audio limits in a built-in definition, 44.1 kHz and 16-bit, so no WAV is sent that it can't play; covers inside the songs; `PICTURE`, `DCIM` and `Important_Information` reserved; photos in `PICTURE`, Sony's folder, at 320 × 256 for its landscape 160 × 128 screen (#185: a shared kind's folder may be reserved, as Q2 Pod's are); playlists, audiobooks and podcasts off), the Cowon Plenue D2 on stock (`cowonPlenueD2`, firmware `cowonStock`, #43: the Walkman's two drives, Built-in and Card, with no recognition hints, as no drive names are known; FAT32 only; MP3, AAC, ALAC, FLAC, WAV and AIFF (AAC isn't in Cowon's manual, so it and the covers carry an `appNote`); covers inside the songs at 500 px; `System` reserved; playlists, audiobooks, podcasts and photos off), SanDisk's Clip Sport Plus, Clip Sport and Clip Jam on stock (`clipSportPlus`, `clipSport`, `clipJam`, firmware `sanDiskStock`, #80: the Sport Plus has one `disk` drive known by the volume name `SPORT PLUS`, the Sport and Jam a Built-in drive known by `CLIP SPORT` or `CLIP JAM` plus a Card; FAT32; covers inside the songs at 400 px on the Sport Plus and Sport, none on the Jam; the Sport Plus's FLAC limited to 16-bit and its audiobooks flagged past 15 minutes (`longFileWarningSeconds`, SanDisk's AAC limit); audiobooks only on the Sport Plus, podcasts on the Sport Plus and Sport (a place kept per file in `.pos` files); an `appNote` on the Sport Plus's formats (a SanDisk page seen only as a search snippet) and the Sport's podcasts (folder name from owners); playlists off; `Audible` reserved), the Shokz OpenSwim Pro on stock (`shokzOpenSwimPro`, firmware `shokzStock`, #140: the PAW Pico's shape, one Built-in drive known by the volume name `SWIM PRO`, FAT32 or exFAT; MP3, AAC, FLAC and WAV up to 24-bit and 96 kHz; audiobooks in `Audiobooks` and podcasts in `Podcasts`, the folders Shokz suggests, with no place kept; no screen, so no covers or photos; no playlist files; its play order, possibly write order, isn't recorded, as docs/PLAYERS.md §15 item 8 has no field built yet), the HumanWare Victor Reader Stream 3 on stock (`victorReaderStream3`, firmware `humanWareStock`, #141: the first `cardReaderOnly` player outside Android, as it uses MTP over USB; one Card drive, chosen by hand, FAT32 or exFAT; music in `$VRMusic` with relative `.m3u` playlists at its top, as on the Walkman, carrying an `appNote` since only the Stream 2 guide names M3U; audiobooks in `$VROtherBooks` and podcasts in `$VRPodcasts`, HumanWare's bookshelves, each keeping your place; MP3, AAC, FLAC and WAV; no screen, so no covers or photos; the Stream's other `$VR` items reserved), the Mechen M30 on stock (`mechenM30`, firmware `mechenStock`, #38: the DAP Neo's shape, card only with no built-in memory, no USB identity so chosen by hand, FAT32 or exFAT; MP3, FLAC, WAV and AIFF, as Mechen's manual says AAC plays in mono only and doesn't list ALAC; covers inside the songs at 640 px; audiobooks in `Audiobooks`, as Mechen's FAQ mentions them and a resume, with no bookmarks; it lists folders in write order, which, as with the OpenSwim Pro, no field records yet (docs/PLAYERS.md §15 item 8), so its Help page says new albums show up last; no playlist files, podcasts or photos; `MECHEN_M30.HEX` reserved), the Shanling M0 Pro and M1 Plus on stock (`shanlingM0Pro`, `shanlingM1Plus`, firmware `mTouchStock`, #36: the Q2's playlist scheme with `windowsDrive("A")` paths, covers embedded, card only, no USB signature so a Q2 stays a Q2), the HiBy R3 II (2025) and R3 Pro II on stock (`hibyR3II2025`, `hibyR3ProII`, firmware `hibyStock`, #34: the R1's stock firmware without `firmwareInstall`; the R3 Pro II recognised by the R1's IDs with its own product and disk names), the TempoTec Variations V1 and V3 Blaze on stock (`tempotecV1`, `tempotecV3Blaze`, firmware `tempotecStock`, #75: on the X1600E base under TempoTec's name; the V1 without ALAC and with 350 px covers), the Hidizs AP80 Pro Max on stock (`hidizsAP80ProMax`, firmware `hidizsStock`, #172: the V3 Blaze's shape under Hidizs's name), the Hidizs AP80 Pro-X and Surfans F28 on stock (`hidizsAP80ProX`, `surfansF28`, firmwares `hidizsStock`, `surfansStock`, #74, #139: HiBy OS on the X1000/X1000E, standalone; the AP80 writes `A:\` playlists in `playlist_data`, the F28 has no playlists and embedded covers, and reserves `playlist_data`), and "Other Rockbox player" (`rockboxPlayer`, #45: any device named "Rockbox.org" that no model matches, as `Recognition.isFallback`, which `PlayerCatalog.players(matching:)` drops whenever a non-fallback player matches; Card by disk model "SD Card Slot", Built-in with no hints); every Rockbox entry repeats the same Rockbox firmware values, which `BuiltInPlayerCatalogTests` checks for drift, apart from the `featureFacts` of a player checked on a device, now the iPod, and a `photos` block (#186) on the colour screens only: iPod 5th generation and classic, Clip Zip and H2, for Rockbox's image viewer, opened from Files; not the iPod mini's or Clip+'s grey screens, nor Other Rockbox player, whose screen isn't known), `DebugPlayers` (Debug builds only: "Test Player (two drives)", a Q2 copy with a Built-in and a Card drive, to try the drive question with a Q2; kept out of `BuiltInPlayers.all`, so out of the compatibility table, the Help pages and the per-player tests, and added to the app's catalog by `DeviceMonitor` through `PlayerCatalog.withCustom(_:extra:)`), `PlayerCatalog`, `PlayerDefinitionChecker`, `PlayerDrives` (a player's drives, `storage.drives`), `FirmwareSource` (a firmware's `firmwareSource`: download page, update feed, recovery link, how its file is recognised (`ImageCheck`: `.shanlingTar` or `.hibyOTA`) and files known by checksum (`knownFiles`), docs/PLAYERS.md §5.6; read through `InstallableFirmware`), `UnknownFields` (`JSONValue`), and custom players: `CustomPlayerStore` (`players.json`), `CustomPlayerDraft` (the wizard's answers), `CustomPlayerChanges` (what an edit changes, and what's locked), `CustomPlayerTransfer` (import and export files, #18), `AudioFormat` (the five audio formats) |
| `QueueSync/Core/Device` | Device facts: `DeviceProfile`, `ReservedItemRules`, `VolumeInfo`, `CardConnection`, `DriveMatcher` (`DriveSiblings`, which drive a volume is, `DriveSetUpGroup`), `PlayerDriveGroup` (a player's saved drives: `KnownDevice.playerGroupID`, `playerKey` (what the sidebar selects the player by, whichever drive shows), `isSiblingDrive(of:)`, `takePlayerSettings(from:)` for the player-wide settings, and `PlayerDriveLine`, the sidebar lines under a player with more than one drive), `ConnectedPlayerDrives` (which mounted drives make up the connected player; `DriveSyncQueue`, the order a sync goes through them; `DriveSyncResult(s)`, what it did; `DriveEjectFailure`, the message when some drives didn't eject), `DeviceStore` (`siblings(of:)`, `joinPlayerGroup` at setup, `upsertSharingPlayerSettings`), `InstallableFirmware` (a built-in firmware with `firmwareInstall` and a `firmwareSource`: what the install and update-check code works on; `withUpdateNotices` lists those with a release feed and `firmwareUpdateCheck`; `watched(by:)` keeps those a saved card runs, the ones update notices check; `updateKey` keys their saved state), `FirmwareVersion`, `FirmwareUpdates`, `FirmwareSources`, `FirmwareImage`, `HiByOTAImage` (the R1's `r1.upt` check, with `ISOReader`), `ZipExtractor`, `PlayerQueue` (players waiting to sync when several are plugged in, #85: plug-in order, one entry per `playerKey`, `keepOnly(mounted:)` drops unplugged ones; `Arrival` maps a player's auto-sync setting to queue, notify or nothing; a `Reason` that `needsYou` (`.review`, `.firmwareQuestion`, #99) waits behind every player that can sync by itself: `takeNext()` picks those first, `hasPlayerReadyToSync` says if any wait) |
| `QueueSync/Core/SyncEngine` | Planning, diffing, copying, playlists, path guard, safety |
| `QueueSync/Core/Help` | `UserGuide`: reading the user guide for the help window |
| `QueueSync/Core/Updates` | `AppUpdates`: asking GitHub for the latest QueueSync release |
| `QueueSync/Core/BuildFeatures.swift` | What this build includes (the build flags); see "Build flags" in section 6 |
| `QueueSync/App` | App entry point and UI-facing models (`@Observable` classes) |
| `QueueSync/Views` | SwiftUI views |
| `Tests/QueueSyncCoreTests` | Unit tests (Swift Testing) for Core |
| `PlayerDefinitions/` | The built-in players' source (#168): `catalog.json` (`catalogVersion`, `schemaVersion`, the players in app order), `players/<id>.json` (one per player) and `bases/<name>.json` (family bases; today `hiby-os-x1600e`, under the R1, R3 II (2025) and R3 Pro II, also under the TempoTec Variations V1 and V3 Blaze and the Hidizs AP80 Pro Max, and `budget-mp3-actions`, under the AiMoonsa B27, AGPTEK M3 and Ruizu X02, and `android-card-reader`, under FiiO's, HiBy's, Sony's, Shanling's, iBasso's, Astell & Kern's and Cayin's Android players, the Innioasis G3 and Other Android player). A player whose card only syncs in a card reader sets `recognition.cardReaderOnly`, which changes wording, not syncing. See "Adding a player" |
| `Tools/` | Build-time code in the Swift package, never in the app: `PlayerSources` (the merge) and `make-players` (`swift run make-players` writes `BuiltInPlayers.json` from `PlayerDefinitions/`; `--check` only reports) |
| `Config/QueueSync.entitlements` | App Sandbox permissions of the direct download, each one explained |
| `Scripts/` | `install.sh` (build and install in /Applications), `release.sh` (signed, notarized release zip; `--draft` also uploads it to a draft GitHub release), `stamp-version.sh` (build number), app icon and README logo generators, `make-r1-check-kit.sh` with `tag-audio.swift` (the HiBy R1 device-check kit, built into `build/R1-device-check/`), `catalog-key.swift` (the player catalog's signing key: `new`, `public`, `sign`, `verify`; the private key stays in the login Keychain, #50), `publish-catalog.sh` (checks, signs and pushes `BuiltInPlayers.json` to the public `queuesync-players` repo, then waits for the live file; `--dry-run` stops before copying, #50) |
| `docs/` | This guide, the user guide and the on-device check list |
| `CONTRIBUTING.md`, `SECURITY.md` | How to report a bug, send a player (to the `queuesync-players` repo) and open a pull request (GPL-3.0, DCO sign-off, no CLA); how to report a security problem privately |
| `.github/` | The pull request template (a checklist from `CONTRIBUTING.md`: linked issue, device test, `swift test`, docs, sign-off); `ISSUE_TEMPLATE/`: the bug report and feature request forms (both ask for the player and firmware), and `config.yml` (no blank issues; a link to the website's player report page). GitHub adds the private security report itself, while private vulnerability reporting is on |

### Version and build number

`MARKETING_VERSION` (project build settings) is set by hand for releases.
Every build also runs the **Stamp build number** script phase
(`Scripts/stamp-version.sh`), which writes into the built Info.plist
`CFBundleVersion` = `git rev-list --count HEAD` and `QueueSyncBuildCommit` =
short hash (+ `-dirty` when `git status` isn't clean). Without git they fall
back to `0` and `unknown`. `AboutCommand` (`AppCommands.swift`) shows them in
the About panel, above its website link (`SupportActions.website`). The phase needs `ENABLE_USER_SCRIPT_SANDBOXING = NO` (it
runs git and edits the Info.plist). The number goes up by one per commit, so
it "auto-increments as you push" without anyone editing a file.

### Swift features you'll meet

- **`struct` vs `class`:** almost all Core types are `struct`s (values that are
  copied). The UI models are `final class`es because the whole app shares one
  instance.
- **`@Observable`** (Observation framework): SwiftUI redraws any view that reads
  a property of an `@Observable` class when that property changes.
- **`@MainActor`:** code that touches UI state runs on the main thread; marking
  a class `@MainActor` makes the compiler enforce it.
- **`async`/`await` and `@concurrent`:** slow work (reading the library,
  scanning the card, copying) is `async`. Functions marked `@concurrent` run on
  a background thread, so the window never freezes.
- **`Sendable`:** a promise that a value is safe to pass between threads. Core
  values are `Sendable` so they can move between the UI and background work.
- **Security-scoped bookmarks:** how a sandboxed app keeps permission to a
  folder the user chose (here, the card) across launches. See `DeviceStore`.
- **`@AppStorage`:** a property wrapper that reads and writes a UserDefaults
  value and redraws the view when it changes.

---

## 2. How a sync flows, step by step

```mermaid
sequenceDiagram
    actor You
    participant UI as DeviceMusicView / SyncSheet
    participant C as SyncCoordinator
    participant L as LibraryModel
    participant E as Core engine
    participant G as PathGuard / CardFileSystem
    participant Card

    You->>UI: Click Sync (or auto-sync / notification)
    UI->>C: prepare()
    C->>L: load() — re-read Apple Music (read-only)
    C->>E: LibraryHealthCheck ("Mac looks empty"?) — stop if unsafe
    C->>E: SelectionResolver → tracks + playlists to sync
    C->>Card: read manifest + list files (read-only)
    C->>E: SyncPlanner → SyncPlan (adds, updates, moves, removals, playlists)
    C->>E: CardOnlyFinder + AudioTagReader → card-only music
    C->>UI: Preview
    You->>UI: Choose removals / card-only actions, click Sync
    UI->>C: apply()
    C->>E: SyncExecutor.run (background)
    E->>G: every write / move / delete
    G->>Card: approved changes only
    E->>Card: manifest saved every 30 s, before new covers and playlists + at end
    C->>UI: Result — offer Eject, show "update your Q2" steps
```

1. **Start.** You click **Sync** (`DeviceMusicView`), use the menu bar, or
   auto-sync starts it (`AutoSyncController.startSync`).
2. **Re-read the library.** With Music on and access to Music never asked
   for, `SyncCoordinator.prepare` stops here (`LibraryError.accessNotAsked`,
   #274), since reading would bring up macOS's question. Otherwise it calls
   `LibraryModel.load`, which uses `ITunesLibrarySource` to take a fresh, read-only
   `LibrarySnapshot`. Two things about a song can each be a round trip to
   macOS's library service (AMPLibraryAgent): its file's location
   (`ITLibMediaItem.location`) and `hasArtworkAvailable`. For 180 seconds
   after its last app disconnects, the service naps between requests, so one
   question at a time took minutes on a large library (#216).
   `ITunesLibrarySource.askMusic` therefore asks about 8 songs at once
   (`SeveralAtOnce`, on threads of its own), then the `Track`s are made one by
   one. Locations are also remembered across reads by `SongLocationCache`
   while a song's size and date in Music are unchanged.
   Each `Track`'s size and date are its file's own (`SongFileFacts`), not
   Music's: Music's can be old after artwork is added (#264), and its date
   moves with the Mac's clock (#268). The planner, Verify Card, covers and
   the capacity bar all compare those. The read
   reports to a `LibraryReadWatch` (once opened, then songs done of songs
   listed every 100 songs); `LibraryModel` publishes it as `readProgress`,
   shown by the sidebar footer, the Music browser's placeholder and the sync
   sheet (`SyncCoordinator.libraryReadProgress`, while `planningStep` is
   `.music`), each as a `ProgressRing` (#232). A read that makes
   no progress for `LibraryModel.stallLimit` (30 s) fails with "isn't
   responding", or, if it stalled before the songs were listed, with "still
   waiting" and to click Allow if macOS is asking for access
   (`TimeLimit.result(of:stallingAfter:watch:)` races it;
   `ITLibrary` can't be canceled), and the sync stops rather than using the
   previous snapshot; a slow read that keeps moving is waited for (#216).
   Try Again waits on that same read with a fresh stall
   limit, and if it finishes on its own its result is used.
3. **"Mac looks empty" check.** `LibraryHealthCheck.evaluate` stops the sync if
   the library has no songs. (Its second rule, a missing media folder, never
   runs: macOS doesn't give the folder, `ITLibrary.mediaFolderLocation` comes back
   empty.) Songs with missing or empty files, on a drive that isn't connected, or
   that QueueSync needs access to (#284) don't stop it, however many: they're `skipped`, so their copies stay (#322). Nothing on
   the card is looked at. Apple Books and the Podcasts app are read next
   ("Reading Apple Books…", "Reading the Podcasts app…" in the sheet) and get
   their own checks through `AudiobookSource.health()` and
   `PodcastSource.health()`: an unsafe result sets `books`/`shows` to `nil`
   with a note, so that kind is left as it is on the card (the sync goes on).
   So does an `AudiobookError`: a missing `Books.plist` (`noBooksList`) or a
   damaged one, or one with no `Books` array. `AudiobookError.cardNote` words
   its line, `nil` for a missing list with no books on the card. An empty
   `Books` array is what's left after the last book is deleted, so
   `AudiobookPlanner` removes the card's books (#324).
   A kind that's off isn't read at all, with or without access: `LibraryUse` says
   `.off`, and it's planned with an empty list, so everything QueueSync put on the
   card goes and nothing can warn (#312). `.noAccess` (on, without access) isn't
   planned, and the card's files stay.
   A read with every song but no playlists passes this check: it happens when
   the library service stops just before the playlists are asked for.
   `MissingPlaylists.check` looks for that after planning, once it's known what
   would go; its answer is `SyncPlan.missingPlaylists`.
4. **Guard.** A `PathGuard` is created for the card. It verifies the card is the
   confirmed, removable, FAT/exFAT volume with the right UUID, and not inside
   `~/Music` or the media folder. A path that's gone, or has another UUID, is
   `Violation.disconnected`. Right after a card is pulled, its path can answer
   for the Mac's own disk, and anything can fail before macOS says the card was
   unplugged. So planning and `SyncExecutor` ask `PathGuard.isCard(_:at:)` or
   `isCardConnected` before they give an error's own reason.
5. **Resolve the selection.** `SelectionResolver.resolve` turns what you ticked
   into tracks to sync, tracks to skip (cloud-only, DRM, missing), tracks the
   player can't play (`unplayableTracks`, see "Audio formats") and
   playlists. With Sync only checked songs (`SyncSelection.onlyChecked`, on
   by default, #89), songs unchecked in Music (`Track.isUnchecked`) come out
   of the songs and the playlists into `uncheckedTracks`; a copy on the card
   becomes a removal marked `isUnchecked`. **Hidden for now (#217):**
   Apple's iTunesLibrary framework reports every song as checked, so the
   Music tab doesn't show the option and `ITunesLibrarySource.makeTrack`
   leaves `isUnchecked` `nil`, which keeps all of this idle. To bring it
   back, read the checkbox there and restore the toggle together, after
   checking on a real library with a song unchecked.
   **Music off** (`SyncSelection.isEnabled == false`, the Music tab's "Sync
   music onto" box): steps 2 and 3 are skipped, the selection resolves to
   nothing against an empty snapshot, and the planner gets `libraryIDs: nil`
   so every song in the manifest is a removal (reason `.musicOff`), and none
   counts as gone from the library. Each kind of content's selection
   has the same `isEnabled` switch (`ContentSyncChoice`); see
   `DeviceSyncSettings.swift` for adding one (podcasts…).
6. **Read the card.** `SyncManifest.load` reads `.queuesync/manifest.json`;
   `CardScanner.scan` lists the whole card once (reserved items are skipped)
   and `CardScanner.files(in:from:)` takes `Music/` and `_explaylist_data/`
   from that listing. The walk calls `skipDescendants()` only for a reserved
   *folder*: after a file or a link, macOS skips the next folder listed
   instead, without an error (#404; `CardWalkTests`, on exFAT disk images,
   which keep the order files were made in).
   A damaged manifest stops the sync instead of guessing.
   So does anything unreadable (#153): `load` throws `ManifestError.cannotRead`
   unless the card answers that there's no manifest, and the listings note
   folders they couldn't open in `CardReadProblems`, whose `check(profile:)`
   throws if one is the card itself or a folder QueueSync syncs to. Missing
   folders (a new card) and other folders are fine. A card with only Q2 Sync's
   hidden folder isn't taken for a new one: `load` throws
   `ManifestError.setUpByQ2Sync` (`Q2SyncCard`, #388).
7. **Plan.** `SyncPlanner.plan` diffs selection and card: add, update, move
   (rename), adopt (an identical file already there), remove (songs QueueSync
   manages that are deselected, or gone from the library: reason
   `.notInLibrary`), playlists. However many go, no sync asks about it
   (#322). `SyncPlan.isDifferentLibrary` only decides whether to stop for a
   review: when the songs gone from the library are more than half of the
   managed songs on the card, and at least 25. With Music off none are, so
   it never applies.
   Names that differ from Music only in capitals are one name on FAT and
   exFAT, so paths are compared by `caseKey` and nothing above notices. Once
   every song has its path, `SyncPlan.respell` (Respelling.swift, #289)
   compares the spelling on the card, from its listing, with Music's: a folder
   whose songs all agree goes in `folderRenames`, songs that are otherwise
   unchanged become `moves` (`isRespelling`), and updated ones get the new
   spelling as their destination. A folder whose songs don't agree keeps its
   name, or it would change at every sync.
   A photo album's folder follows a new name too (#351,
   PhotoAlbumRename.swift): `PhotoPlanner` asks `PhotoAlbumFolders` and lists
   the renames in `PhotoPlan.folderRenames`. A taken name gets " (2)"; two
   folders are never merged. The plan's other paths stay in the old folder:
   the executor renames after the photos' removals and copies. Audiobook and
   show folders keep their names: some players store the place in a book or
   an episode by its path, and would lose it.
   A song whose name is held by a card file gets a " (2)" name and keeps the
   plain one in `CopyOperation.preferred` / `MoveOperation.preferred`. The
   plan is made before the user chooses what to delete, so
   `SyncPlan.reclaimedNames(freed:)` hands the plain name back when this
   sync deletes that file (#61): the preview passes `pathsFreed(by:)` (the
   user's choices), the executor the paths it actually deleted, and it checks
   `CardFileSystem.fileExists(at:)` again before each copy or rename.
   `SyncExecutor.refuseIfTaken` then refuses a copy (song, book, episode,
   photo or playlist) onto a file that isn't that item's own recorded copy:
   one that appeared after planning (#153). It runs after this sync's
   deletions, so a freed name counts as free, and it never picks a name.
   Playlists (#323): our playlist files that no playlist keeps are always
   removed, before any is written, so `PlaylistWriter.plan` counts their
   names as free from the start. After those removals and before the first
   write, `PlaylistWriter.finalNames` settles every name: a playlist whose
   name still has a file that isn't its own (a delete that failed, a file
   added since the plan) gets the first free " (n)", logged as `NAME KEPT`.
   A renamed one whose own old file couldn't be deleted keeps the old name and
   its entry (`keepingOldName`), so the next sync tries again (#334).
   An entry without a file is dropped once its playlist isn't synced anymore
   (`PlaylistPlan.forgotten`, which counts as work, #333, #335), but not while
   Music shows no playlists at all. After a cancelled sync or a full card,
   `rewritePlaylists` writes only those naming a song whose path changed
   (`PlaylistWriter.namingChangedSongs`, #299), without changing what they
   were last put up for import with.
   A " (2)" from an earlier sync is kept, as for songs.
   Covers have their own check: unless `CoverWrite.isUpdate`, a file at the
   cover's path is the user's, so it's kept and any old record of that path
   is dropped.
   `PlaylistWriter.dropUnchangedWrites` skips playlists already up to date.
   When songs change too, every playlist stays in the plan and the executor
   compares each file once the songs are on the card; for Ready to Sync,
   `unchangedWrites` works out beforehand which files will come out the same
   (from `SyncPlan.entriesAfterSync` and the files' fingerprints), and those
   aren't listed or counted (`shownPlaylistWrites`, #273).
8. **Card-only music.** `CardOnlyFinder.find` lists audio files QueueSync doesn't
   manage. Files the plan adopts (library songs already on
   the card but not in the manifest, as after an interrupted sync) are not
   card-only and are never offered for deleting, nor are managed
   songs gone from the library, which are removals.
   `AudioTagReader.fillTags` opens each file for its tags and length. It stops between
   files when its task is cancelled. Before that, the whole-card
   `CardScanner.scan(…, onListed:)` reports the count of files found so far
   (at most every `listingReportInterval`, 100 ms, and once at the end;
   there's no total) through `buildPlan`'s `onCardListed`;
   `SyncCoordinator.showCardListingProgress` keeps it as
   `cardListingProgress` until `cardCheckProgress` takes over, and the sheet
   shows its `countLine` ("1,240 files") under the spinner (#235). It then
   reports `CardCheckProgress` (files
   opened of those to open, none when there are none) through `buildPlan`'s
   `onCardCheckProgress`; `SyncCoordinator.showCardCheckProgress` shows it in
   the sheet as a ring, with `title` over `countLine`, copying
   `showPhotoReadProgress` (current planning run and `planningStep` only,
   never going backwards). `SyncCoordinator` runs `buildPlan` as
   `planTask`, which Cancel (`close`) and unplugging cancel; `buildPlan` checks
   for cancellation after the card listing and after the tag reads, so
   half-read tags never make a plan. Until a cancelled `planTask` ends (its
   current file), `isUsingCard` stays `true` and the next plan waits for it;
   `CardOnlyFinder.adoptIdenticalCopies` then turns new-song copies into an
   adoption plus a move when an unmanaged file in `Music/` is the same song
   (title, artist, length within 2 s) with exactly the Mac file's size, for
   music copied to the card by hand;
   `CardOnlyFinder.markLibraryMatches` marks ones already in your library.
9. **First sync.** If this Mac hasn't finished a sync to the card yet
   (`hasCompletedFirstSync`, gone after Forget), `AutoSyncPolicy` won't apply
   it automatically, whatever the player's answers (#380). With nothing to do
   it's `.nothingToDo`, as for any automatic sync, and the first sync isn't
   marked done, so the first one with something to do still stops. The preview's "First sync with this card" line shows only
   if the card has no record either (`SyncManifest.hasContent`), and with one
   the automatic sync's reason says the card already has synced files, which is
   also true after a first sync that was cut off (#297). A sync you
   start yourself can be applied straight from the preview. A sync that ran
   to the end (`SyncReport.ranToEnd`: not stopped, not cancelled) marks the
   first sync done, even with per-file errors; only full success
   (`succeeded`) clears a requested playlist re-import (#27).
10. **Preview.** `SyncPreviewView`'s header looks the same with Details open
    or closed: the totals strip (`totalsStrip`: one number per action,
    every kind added up from `countRows` by `columnTotal`; Add, Update and
    Remove always (`alwaysShownColumns`), Rename and Can't Sync only when
    above zero (`shownColumns`); zero dimmed and not clickable; a click sets
    `selectedColumn`, opening Details, and the list then shows only that
    action's group (`shows(_:)` per `ListGroup`), from the top (the List
    takes `.id(selectedColumn)`); clicking again or closing Details clears
    it. Not a scroll to a heading: a List scrolls only to its rows' own ids
    and guesses the height of rows it hasn't drawn, so it landed in the
    wrong section. What you no longer sync counts as Remove, since it's
    always removed, #244), then
    from `PreviewSummary` (Core) the notes the table has no column for
    (`notes(for:)`: conversions blue, songs, playlists and covers to forget grey, drawn by
    `NotesStrip`; songs already on the card that are only recorded are in
    the "Already on" line instead) and
    `storageLine(for:projectedFreeBytes:on:)`, red when it doesn't fit,
    then the "Already on the card" line (`notCopiedSummary`);
    `SyncPlan.summary` is shown only when up to date, ending "except 3
    audiobooks that can't sync" when something chosen can't (its
    `cantSyncWording`), since there's no counts table then. The first-sync line,
    warnings (blockers, before-sync script problems with "The sync
    continues anyway.", `SiblingDuplicates.text`, one line each), then one
    group for choices: the clean-up row (only `plan.cardOnly`: what you no
    longer sync isn't a choice, #244; a Leave All / Delete All menu, Custom
    otherwise, red once anything is deleted, never saying a deleted extra
    file has a copy in your library; **Review…** opens a popover with one
    pop-up per `CardOnlyGroup`, #237; with only one group the row has that
    group's `summary` and `cardOnlyGroupPicker` instead, and no Review…)
    and, with "only
    changed playlists" on and `PlaylistPlan.waitingForImport > 0`, the "I
    imported them on the Q2" row. Another firmware's leftovers aren't on the
    sheet (the player's tab says so). Details (drawn in `.tint`, the accent
    colour, so it isn't missed; `@AppStorage
    "syncPreviewShowsDetails"`, closed by default; not shown when
    `hasNothingToList`) opens one `List` under the header, so the counts
    stay put and the list gets what's left (`detailsHeight` measures the
    header, strip included): the counts table (`classicCounts`: one row
    per kind with work, all five columns always, icon and number per cell,
    zero dimmed, dash where it can't apply; only with nothing picked and no
    filter), the names also chosen for another drive, then the lists
    grouped by action (`ListGroup`): every add, update, rename, removal,
    can't sync (playlists over the limit included), the extra files, then
    notes; within each, songs, audiobooks, podcasts, photos, playlists,
    covers (`audiobookSections(_:)` and the others take the group). The
    filter narrows every kind (`bookAddRows`, `podcastAddRows`,
    `photoAddRows`… beside `filteredLists()`), notes hide while it's on,
    headings stay full colour (`allowsHitTesting`, not `disabled`), and
    **No results** is an overlay, centred, when `hasRows`/`hasAnyRows`
    find nothing. Every heading with a count then reads "12 of 9,214":
    `collapsibleSection` takes the full count as `of:`, worked out only
    while filtering, from the plan's own counts, not by building the
    unfiltered rows (#414).
    Every heading says the action, then the kind ("Add Songs", "Update
    Playlists", "Songs That Can't Sync", #244); playlists and covers are
    split by `PlannedPlaylist.isNew` and `CoverWrite.isUpdate`,
    songs, episodes and photos by their copies' `isAdd` (#396: the file
    isn't on the card, whether or not the record has it; `kind` only says
    whether the record has it, and decides what's adopted and which book
    covers are read again), the books by `AudiobookPlan.updatedBookIDs`. Every row shows its
    action's icon (plus, arrows, pencil, minus), never its kind's. Every
    removal's line says why, worded alike by each reason's
    `explanation(player:)` in `SyncSheet`: `RemoveOperation.Reason` (set
    by `SyncPlanner` from the library's IDs, the unchecked and unplayable
    songs and its `musicEnabled`), `PlaylistRemoval.Reason` (#321, set by
    `PlaylistWriter.plan` from the library's playlist IDs, the limit and the
    names it writes), `AudiobookRemoval.Reason` (set by `AudiobookPlanner`
    from `selection.isEnabled`, the books read and the unplayable ones),
    `PodcastRemoval.Reason` and `PhotoRemoval.Reason`; every kind
    adds its card path after a dot (#317, playlists #356). The grey Playlists section
    (`playlistNotes`) shows only for a player that imports playlists, with
    playlists written: the other playlist files it will import too, and
    its import step (#241: no line that's true of every sync, so no
    cloud-only note, no cover-source footer under the covers, and no "left
    untouched" line). The first-sync line is one sentence; Newly Recorded's footer
    only counts the songs recorded before; Can't Play footers only point
    to the Remove list. Every section heading goes
    through `band(_:)`: a solid symbol and a dark `.headline` title, with
    the count in grey at the right end (`titleWithCount`), on a full-width
    rounded band at 9 % of the symbol's colour (#413). Its `ListGroup` gives
    the colour and the symbol, by what happens: green added, blue updates
    and renames, red removals, grey the rest (can't sync or play, extra
    files, notes); row icons keep their own colours. `sectionHeader` (opens
    and closes, with an arrow after the count) and `plainHeader` (notes,
    such as the playlists' limits and import step) both take the group. No
    opaque layer under the band: in dark mode it loses the colour. A throwaway
    app showed a section header's band lines up with the rows and stays
    pinned while scrolling; a heading drawn as a list row with
    `listRowBackground` did neither. With Details open the sheet is 725 pt,
    or taller for a list of `minimumListHeight` (#62), but never taller
    than its window allows (`readsSheetSpace`).
    Removals are on (#244); card-only files default to **Leave**.
    `SyncSafety.assess` lists blockers (unsafe library, doesn't fit, or an
    update doesn't fit next to its old copy, `SyncPlan.copyShortages`, #369).
11. **Confirm.** Deleting card-only files asks once. Nothing else does: the
    list has just been shown. Sync Now and automatic syncs stop at this sheet
    for a different library (`AutoSyncPolicy`), not for how much is removed.
12. **Apply.** `SyncExecutor.run` (background) works in this order:
    card-only deletes → removals of every kind (songs, audiobooks, episodes,
    photos, #383) → folders that get other capitals (`FolderRename`,
    after which the record is saved) → adoptions
    → moves → songs → audiobooks (an updated book's files that got another
    name go right before) → episodes → photos → covers → playlists.
    `SyncPlan.copyShortages` repeats this order: change both together. Every change goes through `CardFileSystem`,
    which asks `PathGuard` first. The manifest (compact JSON) is saved at most
    every 30 seconds and always at the end, however the sync ends; after a
    crash, songs copied since the last save are adopted by the next sync.
    Covers and playlists can't be adopted (they'd look like the user's own),
    so new covers, and new and renamed playlists, are listed in the saved
    manifest just before the first is written (#280): one more save for each
    kind, none when there's nothing new. The listing (`upcomingCovers`,
    `upcomingPlaylists`) is only in what's saved during the sync, never in
    the `manifest` the ownership checks ask, so the save at the end has only
    what was written. A cover that replaces an older one isn't listed: its
    new source key would make the old picture look up to date. A log
    line is written for every change. While it runs, `run` holds a
    `ProcessInfo` activity, so the Mac doesn't idle-sleep (#153); a `defer`
    ends it however the sync ends. Verify's fixing runs through it too;
    planning and Verify's check don't hold one.
    **Scripts (#174).** The user's Before scripts run ahead of step 1, in
    `SyncCoordinator.prepare`; After scripts in `finishAllDrives`, once every
    drive ran to the end (`DriveSyncResults.ranToEnd`) and before the result
    and the automatic eject. Both show as the phase `runningScript`.
    `keepsConnectedForScripts` stops the automatic eject while a script may
    still be using the player; the notification then says why
    (`AutoSyncController.keptForScriptLine`).
13. **Finish.** Every result window starts with `ResultHeading`: the title and,
    under it, `SyncCoordinator.playerName`, the player that synced, as another
    may be showing by then (#285). The result sheet shows the numbered steps for the Q2
    (`DeviceProfile.postSyncSteps`) *before* any eject, so they're seen
    however the card is ejected, in one box (`calmBox`, as Ready to Sync's
    choices) with **Don't show these steps again**, which leaves out the eject
    and library steps from the player's next sync (#290:
    `KnownDevice.hidesSyncSteps`, saved for the player that synced through
    `DeviceMonitor.setHidesSyncSteps(_:uuid:)`, as is its opposite, the
    General tab's **Show what to do next after a sync**, and taken into
    `SyncCoordinator.hidesEverydaySteps` when a sync finishes, so the open
    window keeps them). It also offers **Eject** (never automatic; closes
    the sheet if it works). On problems, the card stays mounted and errors are
    listed. While this or any other sheet but the welcome is open,
    the sheet (not the window behind it) presents the
    `DeviceMonitor.errorMessage` alert (`deviceErrorAlert`, attached in
    `RootView`), so an error such as a failed eject shows at once. A new sheet
    needs the alert too, and a place in `isSheetShowingDeviceError`.

---

## 3. Major types and functions

Each entry: **purpose · inputs → outputs · options · side effects**.

### Models (`Core/Models`)

| Type | Purpose | Notes |
| --- | --- | --- |
| `Track` | One song, copied out of Apple Music into a plain value | `availability` says if it can be copied (`available`, `cloudOnly`, `drmProtected`, `fileMissing`, `unsupported`). `effectiveAlbumArtist` mirrors Q2 Pod's album grouping. `unavailableReason` words why it can't be copied; for `fileMissing` it checks the last known path (Trash, unmounted `/Volumes` drive, or moved). |
| `Playlist` | One playlist: name, kind (regular/smart/folder), ordered track IDs | Smart playlists are their current contents. |
| `LibrarySnapshot` | Immutable picture of the library | `artistGroups`, `albumGroups`, `genreGroups` build the selection lists, once per snapshot (`memoized`, shared by copies, lock-protected); `groupsByID` looks rows up. `SortKey` sorts like the Q2 (ignores leading The/A/An); every name and title column, list and table, sidebar browsers and Q2 tabs, sorts with `SortKey.order` (#103). |
| `LibraryMarks` | The library browser's marks: per song `TrackPlacement` (on Q2 / next sync / not chosen / can't sync), per group `GroupMarks` counts, which books and episodes share: `count(_:canSync:isUnchecked:)` adds one item, `standing` is the icon and the sort order. A song on the player that can't be copied anymore counts as on it, and in the total it's compared with (`possible`, #376) | Built once per library read, card record and selection (it resolves the selection); compares against `CardContentsRecord`. |
| `LibrarySearch` | The library browser's search (`results(in:of:includingSubtitles:)`): which groups stay listed, and the songs shown for each | Every word must be in the group's name, or in one song's title, artist, album artist or album (`localizedStandardContains`: case and accents ignored). Goes through every song, so the view runs it off the main thread. |
| `SongListCSV` | CSV text of the songs on the Q2 or chosen for it (`make(snapshot:marks:)`) | Pure text. File › Export Song List… (`SongListCommands` in `AppCommands`) builds the marks for `devices.referenceContents` and saves it with an `NSSavePanel`, which starts where `ExportFolder` says (Documents, then the last folder an export used; shared with `CustomPlayerExportSheet`, #307). |
| `PhotoSelection`, `PhotoAsset`, `PhotoAlbum` (#68) | The Photos tab's settings for one Q2 (source, All or Selected albums, Only favorites, the recent period; no full-resolution option since #129, and an old `fullResolution` key is ignored), and our read-only view of the Photos library | `PhotoSyncSource.folder` is stored but not built yet. `PhotoAlbumKind.isIncludedByAll`: only user albums come with "All"; Favorites, Recently Added, media types and Hidden must be ticked. A `PhotoSource` reads the library (`FixturePhotoSource` in tests). `PhotoSearch` filters it for the Photos browser, like `PodcastSearch` (#316), and the albums for the Photos tab. |
| `PhotoMarks` | The Albums browser's marks: per photo `TrackPlacement` (on Q2 / next sync / not chosen) and per-album "on Q2" counts | Marked per photo, not per copy: a photo in two albums is on the Q2 if either copy is (`CardContentsRecord.photoAssetIDs`). "Next sync" is `PhotoPlanner.wantedKeys` for the Q2's applied settings, so it matches what the sync copies. |
| `PodcastEpisode`, `PodcastShow`, `PodcastSearch` (`Podcast.swift`, #20) | The podcast episodes the Podcasts app has downloaded, grouped by show; `PodcastSearch` filters them | Read-only values; `ApplePodcastsSource` builds them. |
| `AudiobookMarks` | Where each audiobook stands against a Q2 for the sidebar's Books browser (on Q2, next sync, not chosen, can't sync); also when the Audiobooks section shows (#70) | The audiobook counterpart of `LibraryMarks`. |
| `ContentKind` (#6) | The registry of content kinds (music, audiobooks, podcasts, photos): title, icon, the feature block that turns each on (`folderName(in:)`, `isSupported(by:)`), its choice in `DeviceSyncSettings`, `syncs(_:on:)` (on **and** supported), and `folderRule(in:)`, what `PathGuard` lets QueueSync do in its folder. Also `DeviceTab` (`tabs(for:)`: General plus every kind some firmware of the player holds), `DeviceSyncSettings.choosesNothing(on:)`, and `ComparedPlayer.shownKinds` / `KnownDevice.shownKinds(in:)`, which decide which kinds' sections the sidebar shows for the compared player (#81) | Every `switch` over it is exhaustive, so a new kind (video) makes the compiler list each place that needs an answer. |
| `DroppedMedia`, `DropDestination` (#107) | Sorts files dropped on the main window by the app they belong in: audio → Music, `.m4b`/`.aa`/`.aax` → Books (checked before audio), images → Photos, movies → video (not synced), the rest → other. Folders count the files inside them (hidden files and packages skipped, at most `folderFileLimit`, 2,000) | Names and folder listings only (`UTType(filenameExtension:)`); never opens or copies a file. `DroppedMediaSheet` shows it. |
| `pluralized(_:_:)` (`Pluralize.swift`) | "1 song" / "12 songs" in one place, so messages never say "1 songs" | Regular nouns that add an "s" only. |
| `fileSizeText(_:)` (`FileSizeText.swift`) | "7 MB" with a no-break space, for a size inside a sentence, so a line never ends between the number and its unit (#375, #381) | The sync window's sentences and the firmware screens (`FirmwareWording.sizeText`) use it; sizes on their own, as in tables, don't need it. |
| `SyncSelection` | What you ticked for a device | Stores *intent* (artist/album/genre/playlist IDs) so new albums by a ticked artist sync automatically. `onlyChecked` leaves out songs unchecked in Music (#89); hidden and idle for now (#217). |

### Help (`Core/Help`)

| Type | Purpose | Notes |
| --- | --- | --- |
| `ProductLinks` | The web addresses the app's own links open, one per link (#258) | `website` (emediadesigns.com/queuesync: Help › QueueSync Website, the About panel, and the Help window's link when the guide is missing), `releaseNotes` (Help › Release Notes: the GitHub releases page), `latestRelease` (a new version's download page, `UPDATE_CHECK`), `reportProblem` (Help › Report a Problem…: the website's Support page, #205), `playerReport` (Send a Player Report… in the Help menu and on the General tab, and the Export sheet's link: the website's player report page, #265) and `coffee` (Help › Buy Me a Coffee). The Q2 Pod definition has its own `howToGetURL` (builds without `FIRMWARE_INSTALL`). |
| `UserGuide` | `docs/USER_GUIDE.md` parsed into sections (one per `##` heading) and blocks, plus one section per player page | `load(read:)` reads the main guide, then every `.md` under `docs/guide/` it links to, directly or through another page; each becomes one page under "Players" in the help window, titled by its `#` heading, in the order first linked. Paths are relative to `docs/`, so links are ordinary relative links that work on GitHub too. A page's anchors are its path, `#`, and GitHub's anchor (`guide/players/hiby-r1.md#connect-your-r1`); the main guide's stay bare. Foundation parses the Markdown. Links to any other file aren't allowed: the app has no copy of them and the repository is private, so they're shown as plain text. `problems` lists broken heading and page links, links to files and content the window can't draw (images, HTML). A block of HTML holding only a picture (`<p>`, `<picture>`, `<source>`, `<img>`, no text) is left out instead: that's how the guide's screenshots follow light and dark mode on GitHub (#225). `UserGuideTests` requires `problems` to be empty for the real guide, so a new kind of content needs support here and in `HelpView` first. It also checks there's a page per built-in player (titled with its name, in `BuiltInPlayers.all` order), and that every page is in the project file's resources with a unique file name (the bundle keeps only file names). **A new player page:** add it under `docs/guide/players/`, link it from the guide's Contents and chapter 1 (and 6 if it has library steps), and add it to `project.xcproj`. |

### Library (`Core/Library`)

- **`LibrarySource`** (protocol) · `loadSnapshot() async throws -> LibrarySnapshot`
  · read-only by design (there is no write method).
- **`ITunesLibrarySource`** · the real library via `ITLibrary`. Keeps songs only
  (no videos, podcasts, audiobooks), skips built-in playlists, asks the file
  system for each file's size and date only. Side effects: none; may trigger macOS's "access Apple Music"
  prompt. This is the **only** file that imports `iTunesLibrary`.
- **`AppleBooksSource`** (`AppleBooksSource.swift`) · the audiobooks in Apple
  Books, read from `Books.plist` in its folder, through a read-only bookmark
  the user granted. A part outside that folder is never read. Also holds
  `AudiobookProtection` (checks each file for DRM), `EmbeddedArtwork` and
  `FixtureAudiobookSource` for tests. With `usesFileTags` (#147), a book
  that can be copied is named by its first part's own tags.
- **`AudiobookTags`** (`AudiobookTags.swift`) · those tags, read with
  AVFoundation: `bookTitle(partCount:)` is the album, or the title for a
  one-file book (a split book's titles are "Part 1 of 2"); `bookAuthor` is
  the author, album artist or artist. `nil` keeps Apple Books' value. The
  setting is app-wide (`AudiobookLibraryModel.fileTagsKey`, off by default),
  so the browser and every card agree; `AudiobookLibraryModel.source` reads
  it for each read, syncs included. Books are matched by ID, so a new name
  never recopies a book, and `AudiobookPlanner` keeps a recorded book's
  folder. A part is copied again when its size differs or its file was
  modified after the record's `syncedAt` (`AudiobookPlanner.sourceChanged`,
  #269); `FolderCovers` then makes the book's cover again. Ticked authors are matched by name (`authorKey`), so they can
  stop matching; the setting's footer says to check them.
- **`FixtureLibrarySource`** · fake library for tests and previews (in code or
  JSON).
- **`LibraryHealthCheck.evaluate(_:) -> LibraryHealth`** · the "Mac looks
  empty" guard: no songs. Its media folder rule needs `mediaFolderURL`, which
  macOS leaves empty, so only test libraries reach it.
- **Songs outside ~/Music (#284)** · the sandbox lets the app `stat` a file
  anywhere but open one only in `~/Music`. `SongFileFacts.isBlocked` asks with
  `access(R_OK)`, which doesn't open the file: `EPERM` is the sandbox, `EACCES`
  the file's own permissions (about 0.2 s for 12,000 songs; Desktop and Documents
  are blocked too). Such a song is `TrackAvailability.noAccess`: skipped, its copy
  and covers on the card kept, like a missing one. `SongPlace` works out the drive
  or folder from the song's path, links followed, for the reason, the Music tab's
  line and the Open panel.
- **Songs macOS asks about (#361)** · the sandbox lets the app into Downloads (for
  backups), but macOS has a privacy question of its own there, and the first song
  opened waits for the answer. So `SongAccess` holds back every song outside
  `~/Music` whose place wasn't allowed, whatever the sandbox says, and
  `SongFileFacts.isBlocked` asks both. In a folder that holds several places (the
  home folder), only those where `SongAccess.open` opened a song count. Nothing looks
  inside a song that waits either: the format, limit and artwork readers check
  `Track.mayOpenFile` (`AudioFormatReader.closed`). A new reader of song files must, too.
- **Empty files (#283)** · a 0-byte file counts as a missing one:
  `TrackAvailability.fileEmpty` for songs (`ITunesLibrarySource`) and
  audiobooks (any empty part, in `BooksList.audiobook`; checked before "none
  there", which means only in iCloud), and `PodcastEpisode.isEmptyFile`. All
  three say `TrackAvailability.emptyFileReason` in lists and
  `emptyFileExplanation` in tooltips. They're in the plan's `skipped`, so the
  copy on the card stays. `PodcastSelection.skipped(from:)` lists an empty
  episode only if the rule or a tick would copy it were it whole; the rule
  still picks only copyable ones. A file that becomes empty after planning is
  refused by `SyncExecutor.refuseIfEmpty` just before its copy, and by
  `Track.withCurrentFileFacts` for Verify Card's repair (`CardRepair`).
- **`AudiobookHealthCheck.evaluate(folder:)`** · Apple Books' folder is
  reachable. **`PodcastHealthCheck.evaluate(folder:)`** · the database is
  readable and the downloads folder exists; no episodes is still healthy.
  **`PhotoHealthCheck.evaluate(isAllowed:)`** · Photos access is allowed
  (fully or limited); an empty library is still healthy, but
  `PhotoPlanner.plan` leaves the card's photos alone then
  (`PhotoPlan.isLibraryEmpty`, #324), and `SyncCoordinator` adds
  `PhotoHealthCheck.emptyReason` to `unreadSources`. Not with photos off,
  when an empty library stands in for the unread one and the photos go.
  Fixture sources skip the folder rules (protocol extension defaults).
- **`ReadTimeWording.text(_:locale:)`** · "Read in 4s", or "Read in 0.4s"
  under a second.
- **`FinderReveal.items(for:)`** · what "Show in Finder" selects for a group of
  songs: the files if they share a folder, their folders if those share one,
  otherwise nothing.

### Updates (`Core/Updates`)

- Only in builds that set `UPDATE_CHECK`, which every build does (#258).
  `latestReleaseURL` answers 404 until the repository is public and has a
  release that's neither a draft nor a pre-release; the automatic check then
  fails quietly and Check for Updates… says so.
- **`AppUpdateChecker.fetchLatest() -> AppRelease`** · GitHub's latest QueueSync
  release. Only the tag is read; drafts and pre-releases are refused. The page
  opened for a new version is the fixed `downloadPage`
  (`ProductLinks.latestRelease`), never a link from the answer.
- **`AppRelease.isNewer(than:) -> Bool`** · compares the tag with
  `MARKETING_VERSION` using `FirmwareVersion` (`v0.2.0` equals `0.2`).

### Device (`Core/Device`)

- **`DeviceProfile`** · one player running one firmware, resolved from its
  definition (see section 4). Views and the engine read this, never "which
  player is it?".
- **`ReservedItemRules.isReserved(components:) -> Bool`** · decides what the
  app must never touch.
- **`VolumeInfo.read(at:) -> VolumeInfo?`** · reads a volume's UUID, name,
  format, size, removable/internal flags. `bestAvailableCapacity` works around
  exFAT reporting 0 for "important usage". Always reads the disk (clears the
  URL's cached resource values first), so the path guard never trusts a stale
  reading of a card that was unplugged mid-sync (#100).
- **`VolumeEligibility.problem(with:) -> VolumeIneligibility?`** · the safety
  rules for any player's card: never the startup disk or an internal fixed
  disk; must be removable/ejectable and have a UUID. The file system is the
  player's question: `PlayerCatalog.isWorthOffering(_:)` decides whether a
  drive is offered at all (`DeviceMonitor.refresh`): some player reads its
  format (`anyPlayerReads`), or it's removable media formatted NTFS
  (`FileSystemKind.ntfs`, `VolumeInfo.isNTFS`; an NTFS external disk isn't
  removable media and stays ignored), offered only to say a Mac can't
  write it (#110). The setup sheet warns via
  `DeviceProfile.formatProblem(with:)` (NTFS has its own wording), and
  `PathGuard` refuses to write to a card in a format its player can't read.
  A card in the right format that macOS mounted read-only
  (`VolumeInfo.isReadOnly`: a locked SD card or adapter, or a damaged
  card) gets `DeviceProfile.writeProblem(with:)`: it blocks the setup
  sheet, shows as **Read-Only Card** on the General tab, and `PathGuard`
  throws `Violation.readOnlyVolume` with the same text.
- **`CardFormatAdvice.check(layout:profile:)`** (`CardFormat.swift`, with
  `PartitionScheme` and `CardPartitions`) · warns (never blocks) when a card
  isn't one volume filling the card, on the scheme its player needs
  (`DeviceProfile.partitionScheme`: Master Boot Record for the Q2; `nil`
  takes any). It says what's wrong and what it means, never how to erase
  (#152): the views add a **How to Fix This** `HelpLink` to
  `DeviceProfile.cardFormatHelpAnchor`, the "Card format" section of the
  player's Help page (`identity.helpPage`) or the user guide's general one.
  `isConfirmed` is `false` (a grey note) for a scheme the definition
  hasn't checked on a device (`partitionSchemeVerifiedOnDevice`); space
  the player can't use is always a warning. Order: first a scheme that
  isn't the player's (`check(scheme:profile:)`), then any other partition of any format or size (a reused
  Raspberry Pi card: small `bootfs` plus a Linux partition; named in the
  message when the volume is `bootfs`/`boot`), then a volume under 97% of
  the card (unused space; a normal card loses only a 1–16 MB alignment gap).
  The file system isn't judged here (`formatProblem(with:)` does that).
  A player whose disk holds a partition it starts from
  (`DeviceProfile.keepsFirmwarePartition`, the iPod: Apple's firmware and
  Rockbox's bootloader) never gets layout advice, since erasing would leave
  it unable to start.
  The setup sheet asks once a player is chosen, using its storage facts.
  `PartitionScheme` saves as `"mbr"`, `"gpt"`, `"apple"`, `"none"` or what
  macOS reported. `CardPartitions`
  (scheme, volume and card sizes, other partitions' sizes) comes from
  `DriveIdentityReader.cardLayout`: Disk Arbitration media content and sizes,
  plus every leaf `IOMedia` below the whole disk besides the volume. It's read
  once per mount by `DeviceMonitor`. Through the cable of a player with
  `partitionTableHiddenOverUSB` (the Q2, say), the Mac sees only the volume,
  as a whole disk (`.none`), so the checks above don't apply:
  `check(layout:profile:connection:catalog:)`, which the app calls, asks
  `CardConnection.hidesPartitionTable(for:catalog:)` and then warns only if a
  partition table does show up. The card was then erased through the cable,
  which wrote a table inside the card's own partition, and the player can't
  read it (#408). A player without a USB signature isn't recognized, so its
  card gets the usual checks. The General tab's **Partition Scheme** says
  "Not visible over USB" there either way
  (`DeviceMonitor.partitionScheme(for:profile:)`). Unknown never warns. `NewDeviceSheet` shows the warning (Later
  becomes the default button, Continue Anyway stays) and the device page
  shows `CardFormatAdviceSection`.
- **`DeviceStore`** · saves `KnownDevice` records (a tagged `CardID`,
  `.volume(UUID)` for now; the card's name, `volumeName`, saved as `name`; the name chosen in QueueSync, `customName`, if any (#409, all the player's drives); `playerID` and `firmwareID`; optional
  `driveID`, the player's drive (none: its only or Card drive);
  security-scoped bookmark; selection; auto-sync mode and its answers (`autoSyncAnswers`, written only when not the defaults); `hidesSyncSteps` (#290, all the player's drives); first-sync state;
  playlist settings; each extension's state under `extensions`) and ignored
  drives to `devices.json` in the app container. The file has a
  `schemaVersion` (2; none = 1, from before players). `KnownDevice.init(from:)`
  moves old cards into today's shape: no player means a Q2 running its saved
  `firmware`, and the loose firmware and playlist fields move into their
  sections. Unknown fields are kept (`UnknownFields.swift`), and a file from
  a newer QueueSync is read but never written (`isReadOnly`).
  `rememberAccess(uuid:name:playerID:firmwareID:bookmarkData:)` saves a
  newly granted bookmark: a new card gets a fresh record, a known one for
  the same player (**Allow Access…**) keeps its record and changes only the
  bookmark, name and firmware; a known card set up for another player
  starts over. `startingWith:` gives a new record its choices.
  `KnownDevice.followVolumeName(_:)` takes the mounted volume's name, so a
  renamed card shows its new name. `setCustomName(_:uuid:)` renames the player
  on every drive of it.
- **`PlayerName`** (#409) · what a player is called on screen, the only place
  that decides it: `customName`, else the card's name, else (a player with more
  than one drive) the model's short name. Views use `ConnectedDevice.name` for the
  connected player and `DeviceMonitor.name(of:)`, `otherPlayersTitles` and
  `comparingTitles` for others; scripts, notifications and logs get the same
  name. `volumeName` is shown only for one drive as Finder knows it: the open
  panel that asks for access, a drive not set up yet, the tooltips of the drives
  under a player, and a drive's section in the log. `chosen(_:standard:)` turns
  typed text into what's saved (`nil` for empty or unchanged), `state(…)` is Your
  Players' "Connected" / "Last synced Dec 26" / "Never synced", and
  `comparingTitles` adds the drive where both drives of a player are listed and
  the last sync where two players share a name.
- **`Q2SyncCard`** (`Q2SyncChoices.swift`, #388) · notices a card that has Q2
  Sync's hidden folder (`.q2sync`) and not QueueSync's. It's neither synced nor
  changed until it's erased: taken for a new card, photos, playlists and
  converted songs would end up on it twice. It goes by the folder, not by what's
  in it, for every player. `check` throws `ManifestError.setUpByQ2Sync`, or
  `.cannotRead` if macOS can't say. Who calls it: `SyncManifest.load` (so every
  sync, Verify Card, the player's page and the "On Player" marks);
  `SyncCoordinator`, before the scripts and the library reads;
  `DeviceMonitor.confirm` and the setup sheet; `FirmwareInstaller`; and
  `CardFileSystem.createDirectory`, which never makes `.queuesync` beside the
  old folder. `ManifestError.helpAnchor` gives the **How to Fix This** links
  their page. It can come out in a later version.
- **`Q2SyncChoices`** (`Q2SyncChoices.swift`) · what Q2 Sync, QueueSync's
  predecessor, was set to sync to a card, read from its `devices.json` by
  volume UUID: only the four tabs' choices, which both apps save as the same
  types. An erased card has a new UUID, so for one it doesn't know `find` gives the
  only saved card's choices, or all cards for the setup sheet's dialog. `exist()` works before permission (the sandbox lets the app see the
  file, not read it). The setup sheet's **Import My Selections from Q2 Sync…**
  (`App/Q2SyncImport.swift`, an Open panel like `BooksAccess`, with no
  bookmark kept) passes them to `DeviceMonitor.confirm(q2SyncChoices:)`, and
  selects a firmware that holds every kind they switch on
  (`firmware(for:on:selected:)`), as setup starts on the maker's.
  `cardsWithQ2SyncChoices`, in memory only, is for the one-time note that
  Q2 Sync can be deleted (`DeleteQ2SyncNote`: Sync Complete, or Already Up to
  Date). To take it all out: those two files and what uses them.
- **`CardContentsRecord` / `CardContentsStore`** · a Mac-side note of which
  songs, audiobooks, episodes and photos (IDs only; `photoAssetIDs` lists each
  photo once) QueueSync put on each card, saved whenever `DeviceMonitor`
  reads the card's manifest, so the browsers can mark "On Q2" while
  the Q2 is unplugged. Display only: syncing always uses the card's manifest.
  Files deleted from the card are left out once it's been listed (`CardPresence`,
  #397); until then a note made from the same record (`isPart(of:)`) stays.
  Deleted when the Q2 is forgotten.
- **`FirmwareUpdateChecker`** · `fetchLatest()` reads GitHub's latest Q2 Pod
  release; `status(latest:installed:dismissedTag:)` decides what to show.
  `FirmwareVersion` (its own file, in every build: the app update check
  uses it too) parses "1.8.5", "v1.8.5", "V1850". `FirmwareRelease`
  also carries the release's `update.tar` link and GitHub's SHA-256 of it.
- **`CardConnection.classify(_:catalog:)`** · from a `DriveIdentity` (USB IDs
  and names, disk vendor/model), matches each player's `USBSignature`s
  (`allOf` + `anyOf` groups of `DriveMatch`es) and returns `.player(id)`,
  `.lookalikePlayers(ids)` when more than one player's signature matches
  (`PlayerCatalog.players(matching:)`: none is assumed, the setup sheet
  says they look the same and preselects nothing, and the partition table
  is skipped only if every one of them hides it), or tells a card reader
  (`.otherDrive`) from an unreadable drive. `matchedPlayers` lists the
  candidates either way. The Q2's signature is Ingenic + Linux storage
  gadget; the R1's is HiBy's USB IDs + the product "R1" or the disk "HiBy" /
  "R1 U-DISK" (stock firmware sends no USB strings). A hint for the UI
  only, never a safety check. A signature's optional `firmware` names the
  firmware a match proves (every Rockbox player's: "Rockbox.org");
  `PlayerCatalog.provenFirmware(of:identity:)` gives it (#181).
  `PlayerCatalog.startingFirmware(of:identity:)` (via
  `DeviceMonitor.startingFirmware(for:player:)`) is what the setup sheet
  starts on, for the first player and each one picked after: the proven
  firmware, else `FirmwareID.stock`, else the player's only firmware,
  else nothing (#200). Read by `DriveIdentityReader` (App, Disk Arbitration +
  I/O Kit). `ejectStep(playerName:)` words "eject, then go to your player"
  for a cable or a card reader; `syncingWarning(playerName:)` is the sync
  sheet's "Don't disconnect the R1" (a card reader: "Don't remove the
  card").
- **`DeviceProfile.postSyncSteps(connection:includePlaylists:includeCovers:includeSongs:hidesEveryday:)`**
  · the numbered steps after a sync: eject, scan the library, then playlist
  import and cover refresh only when asked for. `hidesEveryday` (#290) leaves
  out the first two, however the library step is worded. `SyncResultView` asks for
  the cover refresh only when `SyncReport.albumCoversChanged` > 0: music
  album covers written or removed, not book or show covers, which Cover
  Flow doesn't show (#114).
- **`FirmwareSources`** · builds a `FirmwareOffer` from the GitHub release
  of a firmware with a release feed (`offer(for:from:)`, `latestOffer(for:)`).
  Its pages, the feed's address and file, and `FirmwareImage`'s file name,
  model, sizes and version styles come from each firmware's
  `firmwareSource` in `BuiltInPlayers.json`, through `InstallableFirmware`. Stock has no offer: QueueSync never reads Shanling's page (it can
  change at any time); the user downloads the file and chooses it.
  `KnownDevice.knownFirmware` is `nil` while the other firmware waits on the
  card to be installed.
- **`SavedStockFirmware`** · each player's stock firmware kept for going
  back to stock, in `Application Support/QueueSync/Firmware/<player id>/`
  under its stock firmware's file name (`update.tar`, `r1.upt`), with a
  record (version, SHA-256, date). `records()` lists them by player;
  `record(for:)` ignores a record naming another player. `save` replaces
  that player's older copy (copied beside it, then swapped in);
  `verifiedFile(for:)` checks the SHA-256 again, then inspects it with
  that checksum, before use. Only stock is saved. The single copy older
  builds kept straight in `Firmware` isn't moved (#68). `FirmwareInstaller`
  holds `savedStocks` by player.
- **`FirmwareImage.inspect(_:among:sha256:offers:)`** · checks a firmware
  file; its own layout picks the reader among the player's image formats
  (`notFirmware` if neither fits). `shanlingTar`: GNU tar whose first entry
  `firmware_v20.info` says "Shanling Q2" and a version ("V1.36" = stock,
  "V1890" = Q2 Pod 1.8.9). `hibyOTA`: `HiByOTAImage.check`, then the
  file's SHA-256 must be a `knownFiles` entry (that firmware and version)
  or an offer's digest (that release); otherwise `notConfirmed`. The
  layout is checked even when unconfirmed, so a damaged file or one for
  another player gets that message instead. Also `sha256(of:)`.
- **`HiByOTAImage.check(_:against:player:model:)`** · an `r1.upt`'s layout,
  reading the whole file once: `ota_v0/ota_update.in` lists exactly a
  kernel and a rootfs; each fits its `partitions` limit; each piece
  `<img>.NNNN.<md5>` (numbered from 0000, no gaps) matches its line in
  `ota_md5_<img>.<md5>`; piece 0000 is named with the image's MD5 and
  piece N with piece N−1's; the joined pieces match `img_size` and
  `img_md5`; `ota_compatibility.in`, if there, starts with `compatibility`.
  Errors: `notFirmware`, `wrongModel`, `implausibleSize`,
  `checksumMismatch`. Names come from Rock Ridge `NM` records
  (`ISOReader`: primary descriptor at sector 16, folders across sectors,
  no `CE` continuations), as the plain ISO names are cut short.
- **`ZipExtractor.extract(fileNamed:from:to:)`** · takes one file out of a
  zip (stored or deflate), checking size and CRC-32.
- **`PodDataBackup`** · backs up Q2 Pod's data on the card (`items`: ratings,
  scrobbler log, EQ/, …) to a backup folder (default
  `~/Downloads/QueueSync Backups`; `BackupFolderSetting` in App keeps a chosen
  one as a security-scoped bookmark, refusing ~/Music and the card), reads
  backups, and lists them. If something in `items` is there but can't be read
  (`CardReadProblems`), `backUp` throws `PodDataError.cannotRead` before it
  creates anything (#405). Restore goes through `CardFileSystem.restorePodData`,
  approved by `PathGuard.checkPodDataPath` (only those paths).

### Sync engine (`Core/SyncEngine`)

| Type / function | Inputs → outputs | Side effects |
| --- | --- | --- |
| `SelectionResolver.resolve(_:in:formats:)` | selection + snapshot + the player's `AudioOutputChooser` → `ResolvedSelection` (tracks to sync, skipped, unplayable, playlists, missing count). Uses the snapshot's cached groups and `tracksInLibraryOrder` (sorted once), so it's cheap enough for every Music-tab redraw; `prepare(_:)` builds those off the main thread right after a library read | none |
| `DriveChoices.make(settings:snapshot:formats:books:shows:)`, `SiblingDuplicates.find(mine:theirs:driveName:albumGroups:)` | a drive's settings resolved against this sync's library reads; this drive's and a sibling drive's choices → what both choose (songs, named by album; playlists; audiobooks; podcast episodes; photos aren't compared), `text(player:)` the warning ("Also on Built-in: …"). `SyncCoordinator` compares with each sibling's saved settings (`DeviceMonitor.siblingDrives(of:)`, mounted or not) into `SyncPreview.duplicates`; the preview shows a warning, never a block (docs/PLAYERS.md §7.1) | none |
| `FilenameSanitizer.sanitizeComponent(_:fallback:maximumBytes:)` / `sanitizeFileName` | text → FAT/exFAT-safe name (NFC, forbidden chars → `_`, trimmed, DOS names, ≤100 UTF-8 bytes); `sanitizeFileName` also drops one audio extension from the end of the base (`droppingAudioExtension`, "Custard Pie.mp3" → "Custard Pie") | none |
| `CardLayout.preferredPath(for:)` | track → `Music/<Album Artist>/<Album>/<disc-track> <Title>.<ext>`; the extension comes from `AudioOutput` (the source's own, or `m4a`/`mp3`/`flac`/`wav` for a song to convert; `CardLayout.conversion` carries the Music tab's boxes) | none |
| `CardLayout.variant(of:number:)`, `isSameOrVariant`, `respelled(_:as:)`, `caseKey` | name collisions (" (2)"), case-insensitive comparison | none |
| `PathGuard.check(_:for:)` | card path + operation → approved URL, or throws `Violation` | none (checks only) |
| `PathGuard.checkAppleDoubleCompanion(of:)` | managed file → its `._` companion URL | none |
| `PathGuard.checkStrayAppleDouble(_:)` | `._` file in Music/, the playlist folder or a content folder (`ContentKind.folderRule`, two levels), or the root companion of one of QueueSync's folders (`isOwnFolderCompanion`) → approved URL (AppleDouble signature required) | none |
| `CardFileSystem.removeStrayAppleDoubleFiles()` | end-of-sync sweep of the `._` files in those places (#261). It never enters `.queuesync`, whose `._tmp` is removed by `cleanTempFolder()` (#362) | deletes those files only |
| `CardFileSystem` | `copyFromMac` and `writeAtomically` (both return the file's `CardStamp`, its SHA-256 worked out from the bytes as they're written, #346, and flush the file to the card before its rename, #363, the sync record too, #349), `convertFromMac` (into a Mac temp file, then `copyFromMac`), `move` (never over another file; other capitals for the same file are allowed), `renameFolder` (capitals only, #289; a new name with `allowingNewName`, for photo albums, #351), `removeFile`, `createDirectory`, `removeEmptyFolders`, `removeAppleDoubleCompanion`, `CompanionBatch` (the companions of up to 100 files written with `writeAtomically(leavingCompanion:)`, deleted together, #287), `cleanTempFolder`; a copy that fails or is cancelled takes the empty folders it made away again, and `CardFileError.reading(_:)` words a Mac file that can't be read (#279); deletes and renames try both Unicode forms of a name (`inEitherNameForm`) | **the only card writes**, each guarded |
| `SyncManifest.load` / `save` | card ↔ record of managed songs, playlist files, playlist fingerprints, covers and each file's `CardStamp` (newer fields are optional, so older manifests load; sections it doesn't know are kept, and a newer `formatVersion` stops the sync with `ManifestError.newerVersion`) | `save` writes `.queuesync/manifest.json` atomically (temp file, flush, rename); if that fails, the old one stays |
| `PlaylistNaming.disambiguate(_:folders:)` | selected playlists → same-named ones in a folder renamed "Folder - Name" | none |
| `PlaylistImportRule.needsImport(...)` / `digest` / `knownDigest(of:at:in:)` | a playlist's bytes + its last fingerprint, which counts only for the name it was put up under (#332), → whether it goes up for the Q2's Import (with the setting on, only changed playlists are added to `_explaylist_data`; unchanged ones come out only when `SyncOptions.playlistsWereImported` is set from the sync window's checkbox). One in the folder that's damaged (`CardFileSystem.playlistIsDamaged`: other bytes than its stamp under the same date, to 3 seconds) is written again (`PlaylistPlan.damagedInImport`), unless that checkbox is set (#364) | none |
| `AlbumCovers.folderImageRules(_:on:)` | the player's `albumCovers` + the Add covers switch → the rules for folder images, or `nil` when covers are off or `AlbumCoverFeature.style` is `.embedded` (the player reads artwork inside song files only, docs/PLAYERS.md §5.1.1); `nil` also takes away QueueSync's folder images. `SyncCoordinator` uses it for album, book and show covers alike. A style this version doesn't know reads as `.folderImage`. `playerUsesNoFiles(_:on:isCustomPlayer:)` tells the two apart for the reason under **Remove Covers** (`SyncPlan.reasonForRemoving(cover:)`, #370) | none |
| `PhotoAlbumFolders.rename(albumID:title:folder:recordedTitles:)` | an album's title and its recorded folder → its `PhotoAlbumRename`, or `nil` when the name is right already. `pendingFolderRenames` goes in the saved record before the first rename; cut off then, `SyncManifest.load` applies those that were made (#351) | changes nothing itself; the executor renames with `CardFileSystem.renameFolder` |
| `AlbumCovers.plan(tracks:finalPaths:manifest:cardFiles:)` | songs' final paths → `[CoverWrite]` (one `cover.jpg` per album folder; skips folders with the user's own cover/folder image; manifest `albumCovers` records QueueSync's, album, book and show covers alike; `AlbumCovers.write(in:…)` is the per-folder rule all three share; `CoverWrite.isUpdate` is set when it replaces a cover of QueueSync's whose picture changed, so the preview counts it as Update, #113; if the finished JPEG turns out to be the file on the card, the executor only records the new key, #291). A picture the user put in a cover's place, under its name, is left alone (`coverWasReplaced`, #350) | none |
| `LostArtwork.correct(_:album:coversOnCard:artwork:fileCheck:)` | the songs to sync → the same, with `hasArtwork` set to `false` for those that lost their artwork although `hasArtworkAvailable` still says yes (#353): Music gives no picture (`AlbumArtworkProviding.artwork(for:)` is `.none`; `.unknown` if the library didn't open or lacks the song) and the song's own file is known to have none. `SyncPlanner.plan` runs it before covers are planned, and `CardRepair` before it plans the covers to fix (#386). Per album, up to the first song with a picture or whose picture is a cover on the card, so normally no file is opened and the library isn't either. A WAV is the exception (#366): its file never changes with its artwork, so Music is asked for its picture at every sync, and the picture's fingerprint (`Track.artworkFingerprint`, the start of its SHA-256) goes into `AlbumCovers.sourceKey` as `ID@date#fingerprint`. When Music can't answer, or isn't asked, the recorded fingerprint of the same song and date counts, so the cover stays. Also returns the albums where it's uncertain | reads song files and the library, only when needed |
| `FileArtwork.isIn(_:)` / `isInFile(of:)` | a song's file → whether it has a picture inside: yes, no, or `nil` when uncertain (unreadable, damaged, a tag that isn't understood, another type). MP3 and FLAC by `ID3Cover` and `FLACTags`, MPEG-4 with every box checked, WAV and AIFF by the ID3 tag in their `id3 ` or `ID3 ` chunk, as AudioToolbox doesn't answer for those two. `AudioFormatReader.artworkProof` caches certain answers | none (reads only) |
| `AlbumCovers.withoutArtwork(tracks:skipped:finalPaths:manifest:cardFiles:preferredPath:fileCheck:coverWasReplaced:)` | the same songs → QueueSync's covers whose album has no artwork in Music anymore, with the album's songs (#340), planned as `SyncPlan.coverRemovals` and `coversWithoutArtwork`. Only when Music says so for every song in the folder, each song's own file is known to have no picture (`FileArtwork`, #353), and no chosen song of the album is missing, empty or only in iCloud. The executor asks for the songs' artwork again (`isStillWithoutArtwork`) before it removes one, since a library read can go wrong; one that doesn't open is no answer, and the cover stays. Books and shows have no such rule: a show's artwork may only not be cached | reads the date of those covers |
| `CardFileSystem.coverWasReplaced(at:entry:)` | a recorded cover → whether the file there is the user's own picture (#350). Asked wherever a cover would be replaced or removed: `AlbumCovers.write`, `withoutArtwork`, covers turned off, `EmptiedFolderCovers`, and by the executor right before it does either, which then drops the record. `AlbumCovers.isOurs`: QueueSync's if the file has the date in its stamp (other bytes are then damage) or the same bytes. It's stricter than Verify Card's `isSameDate`, which allows for time zones. Without a stamp (an older record), `isAsWritten` compares the date with `writtenAt`; a cover only listed when a sync was cut off (`CoverEntry.isUpcoming`) may be up to two minutes later. In doubt the file stays | reads a cover's date, and its bytes if the date is another one |
| `FolderCovers.plan(books:audiobooks:shows:podcasts:manifest:cardFiles:)` | the book and show folders after the sync (`bookFolders`, `showFolders`: kept, adopted and copied, minus removals) → `[CoverWrite]` for book and show folders (#81, #82). `CoverWrite.source` says where the picture comes from: `.track` (Apple Music), `.embedded` (`Audiobook.artworkFileURL`, read by `EmbeddedArtwork` at sync time) or `.imageFile` (`PodcastShow.artworkURL`). Planned in `SyncCoordinator.buildPlan` under the same **Add covers** switch, with `FolderCovers.cardFiles(audiobooks:podcasts:)` (the folders' own `CardFolderListing`s, which the book and episode planners use too) as `cardFiles`: the whole-card scan skips reserved root folders, so it never saw an existing `cover.jpg` (#101); the executor's cover step keeps a cover while its folder holds a managed song, book or episode | none |
| `EmptiedFolderCovers.find(plan:manifest:isOnCard:coverWasReplaced:)` | the finished plan and the manifest → the recorded covers whose folder holds no managed song, book or episode after the sync, minus `coverRemovals` (covers off). The executor's step-6 rule worked out ahead, stored in `SyncPlan.coversInEmptiedFolders` by `SyncCoordinator.buildPlan` for Ready to Sync's Covers Remove count, the Sync button's number (`coverRemoveCount` in `removeCountOnSync`) and **Remove Covers** list (each row with its reason, `CoverRemovalRow`). Covers whose file is already gone are left out (#341); `SyncPlan.forgetMissingCovers(isOnCard:)` does the same for `coverRemovals`, moving them to `forgottenCovers`, which only changes the record but counts as work. Preview only: the executor still decides from the manifest at that step, and `isEmpty` ignores it | none |
| `EmbeddedCovers.decision(track:path:entry:sourceChanged:sources:notCopyable:keepingCovers:rules:)` | for a player whose `albumCovers.style` is `.embedded` with Add covers on (`EmbeddedCoverRules.make`; `nil` otherwise): one song → `CoverDecision?`: `.add(EmbeddedCover)` (the album's picture song from `albumSources`, the same first-song-with-artwork rule as folder covers; key = `AlbumCovers.sourceKey` + `@maximumPixels`), `.leaveOut` (the file has artwork of its own), or `nil` (no cover in play: not an `.m4a`/`.m4b`/`.mp4`/`.mp3`/`.flac` copy (`EmbeddedCoverWriter.handles`), or no album artwork). A copy keeps the cover it has while the song its picture came from is in `notCopyable`: chosen, but its file is missing or empty (#326), it's only in iCloud (#331), or it's too big for the card; or while it isn't certain that the album lost its artwork (`keepingCovers`, #353). Recorded answers (`Entry.embeddedCover`, `Entry.coverLeftOut`) are trusted while the Mac file is unchanged, so `fileHasArtwork` (`AudioFormatReader.hasArtwork`: `EmbeddedCoverWriter` for MPEG-4, MP3 and FLAC, AudioToolbox's `kAudioFilePropertyAlbumArtwork` otherwise, cached) reads each file once. `SyncPlanner` puts the decision on `CopyOperation.cover` (its `bytes` add `estimatedBytes`), never adopts a song that would get a cover, turns a move into an update when the cover changes, plans "New cover" / "Cover removed" updates (`EmbeddedCovers.updateReason`), and lists unchanged songs found to have their own artwork in `SyncPlan.coverLeftOut` for the executor to record (#111) | none |
| `LyricsReader.lyrics(in:)` | a Mac song file → the lyrics inside it (`AVAsset.lyrics`, then `©lyr` / `USLT` metadata), cleaned (`\n` line endings, trimmed), or `nil`. The iTunes library framework has no lyrics text. The executor reads it before each conversion into `ConversionTags.lyrics`, written as MPEG-4 `©lyr` (`AudioConverter.metadata`), ID3 `USLT` (`ID3Tags.languageTextBody`) or FLAC `LYRICS` (`FLACComments`) (#196). MPEG-4 to MPEG-4 conversions already copy every tag | none (reads only) |
| `SourceTagReader.tags(in:)` | a Mac song file → `SourceTags`: the fields a converted copy keeps that the library doesn't hold (#197): work, movement name, number and count, ReplayGain (track and album gain and peak), copyright, label, ISRC and seven MusicBrainz IDs. Read with QueueSync's own parsers: an MP3's ID3v2 tag (`ID3Cover.readTag`; v2.2 names via `v22to23`; flagged frames skipped; `TIT1` is the work only beside a `GRP1`), a FLAC's Vorbis comments (any case; label also `ORGANIZATION`, `PUBLISHER`), an MPEG-4 `ilst` (`©` atoms, `----:com.apple.iTunes:` items). WAV, AIFF and anything unreadable give none. `SourceTagField` names each field in all three formats, as MusicBrainz Picard writes them; the writers use the same table. The executor reads it before each conversion into `ConversionTags.file` | none (reads only) |
| `ConversionTags` (library fields) | `Track`'s `trackCount`, `sortTitle`, `sortArtist`, `sortAlbum`, `sortAlbumArtist`, `sortComposer`, `grouping`, `comments`, `bpm` (read from `ITLibMediaItem` and its album and artist; the framework has no work or movement) → written as ID3 `TRCK` "3/12", `TSOT` `TSOP` `TSOA` `TSO2` `TSOC`, grouping in `TIT1` and `GRP1`, `COMM`, `TBPM` (`ID3Tags`); Vorbis `TRACKTOTAL`, `TITLESORT`…`COMPOSERSORT`, `GROUPING`, `COMMENT`, `BPM` (`FLACComments`); MPEG-4 `trkn` total (`AudioConverter.metadata`) and `MP4Tags` items (#197) | none |
| `MP4Tags.items(_:)` | `ConversionTags` → `ilst` item boxes AVFoundation has no key for: `sonm` `soar` `soal` `soaa` `soco`, `©grp`, `©cmt`, `tmpo`, `©wrk`, `©mvn`, `©mvi`, `©mvc`, `cprt`, and `----:com.apple.iTunes:` items (ReplayGain, LABEL, ISRC, MusicBrainz IDs). Box types are Latin-1 (`©` is 0xA9). `AudioConverter` writes AAC and Apple Lossless copies of non-MPEG-4 songs to a Mac temp file, then adds these with `MP4Cover.pieces(for:addingItems:)` as it writes the destination (a file that refuses is copied as it is). Copies of MPEG-4 songs keep the source's items instead (#197) | none (makes bytes) |
| `MP4Cover.pieces(for:jpeg:)` / `pieces(for:addingItems:unlessHas:)` / `hasArtwork` | an MPEG-4 file → the file with `jpeg` added as `moov › udta › meta › ilst › covr`, as `[CopyPiece]` (the new `moov`, and byte ranges of the source for every other box; missing `udta`/`meta`/`ilst` are made; `stco`/`co64` offsets past `moov` move by the added bytes), or `nil` for a file that already has a `covr` (`addingItems` adds any item boxes, the same way, refusing only when `unlessHas` names an item the file has), a fragmented file, a 64-bit or over-64 MB `moov`, or one that doesn't parse. `CardFileSystem.copyFromMac(source:to:pieces:)` writes the pieces in its usual temp-file steps, checking the pieces' total size; the executor makes one JPEG per album (`CoverImage.makeJPEG` at the cover's `maximumPixels`) and passes it to `EmbeddedCoverWriter.pieces` (which picks `MP4Cover`, `ID3Cover` or `FLACTags` by extension) for a plain copy or to `convertFromMac(…cover:)` for a conversion (`AudioConverter` adds it only when the source has no artwork). Copies whose file can't take the cover are recorded `coverLeftOut`; if the picture itself couldn't be read, `EmbeddedCovers.recordMissing` counts the sync in `Entry.coverPictureTries` and the next sync tries again ("New cover"), until the third (`maximumPictureTries`) sets `coverLeftOut` (#111) | none (reads the Mac file only) |
| `ID3Cover.pieces(for:jpeg:)` / `hasArtwork` | an MP3 → the file with `jpeg` added as an ID3v2 `APIC` frame (front cover), as `[CopyPiece]` (the new tag, then the rest of the source byte for byte): no tag → a new v2.3 tag with 1 KB padding; v2.3/v2.4 → the frame in the tag's own version, into the padding when it fits (same size), else the tag grows; v2.2 → rebuilt as v2.3 through `v22to23` (frames laid out the same in both; empty frames dropped). `nil` for a file with `APIC`/`PIC`, any tag-level flag, a v2.2 frame not on the list, a tag over 16 MB, or one that doesn't parse (#111 step 3) | none (reads the Mac file only) |
| `FLACTags.pieces(for:cover:comments:totalSamples:)` / `hasArtwork` | a FLAC file → `[CopyPiece]` ("fLaC" and new metadata blocks, then the audio frames byte for byte): every block kept in order except PADDING; `comments` (`FLACComments`, from `ConversionTags`, for files QueueSync made) replace the VORBIS_COMMENT block keeping its vendor, or add one after STREAMINFO; `cover` becomes a front-cover PICTURE after the tags only when the file has none; a 0 sample count is set from `totalSamples`; padding fills the old metadata space if the blocks fit (audio doesn't move), else 4 KB. `nil` when there's nothing to change, or for an ID3 tag in front, a first block that isn't STREAMINFO, a type-127 block, a block past the end, metadata over 16 MB. `AudioConverter` uses it on every FLAC it makes; `EmbeddedCoverWriter` for `.flac` copies (#129, #111 step 4) | none (reads the file only) |
| `CoverImage.makeJPEG(from:maxPixels:)` | artwork bytes → baseline RGB JPEG no bigger than the player's `albumCovers.maximumPixels` (what small players decode cheaply) | none |
| `PhotoImage.makeJPEG(from:fitting:)` | a photo (bytes or `CGImage`) → upright baseline RGB JPEG fitting the player's `photos.outputSize`; no metadata kept | none |
| `TimeRemainingEstimator.update(bytesCopied:totalBytes:at:)` / `describe` (`TimeRemaining.swift`) | progress samples → seconds left, "About 12 minutes remaining". Counts bytes for music. Speed = average so far, nudged by the last minute's speed (held to ½–2× the average, weight 0.25) so large files' cache bursts and end-of-file flushes don't swing it (#148); the same speed is `shownSpeed`, changed every 5 seconds at most, which `SyncCoordinator.copyingSpeed` passes to the progress window ("… · 38 MB/s") while `SyncProgress.isCopyingFiles` (#399; not in Verify Card); `forCovers()` counts covers for the album-cover step (`SyncProgress.isAddingCovers`, `coversDone`/`coversTotal`), which has its own bar; the cover removals just before it (planned turned-off covers and covers whose folder has no synced item left) have their own step too (`isRemovingCovers`, `coverRemovalsDone`/`coverRemovalsTotal`, "Removing cover 12 of 180", an estimate from `forRemovals()`; #177) | none |
| `CardVerifier.verify(manifest:sources:only:fileSystem:onProgress:)` / `check` / `compare` / `openOnCard` | every file in the record → `VerifyResult`. With a `CardStamp`: same bytes, fine; other bytes under the same date (`isSameDate`: FAT's 2 seconds, and time zones), damaged; under another date, changed on the card and left alone. Without one, a plain copy is compared with the Mac's file (`VerifySources`), and the rest is counted in `notChecked` by reason (#329, #359). `openOnCard` drops the file from macOS's memory first (`msync(MS_INVALIDATE)`): `F_NOCACHE` alone still reads what's there. Stops if the card is gone | none (reads only) |
| `CardRepair(problems:manifest:sources:profile:fileSizeLimit:freeBytes:sizeOnCard:artwork:fileArtwork:)` | failed files → a `SyncPlan` with only those, made as the record says (conversion, embedded cover), and `reasons` for those that can't be (#346), also for want of space while they're copied (`copyShortages`, #369). A cover's picture is chosen as in a sync, with `LostArtwork.correct`, for the folders of the failed covers only (#386). A missing file sets `isMissing`, so the log says ADD; a missing part of a book that's still there stays an UPDATE, as in a sync (#400) | asks `sizeOnCard`; for a failed album cover, also Music and the songs' files |
| `CardScanner.scan(folder:on:)` / `files(in:from:)` | card folder → files keyed by case-insensitive path (reserved items skipped); `files(in:from:)` takes one top-level folder from a whole-card scan (`""`: the files directly at the root) | none |
| `SyncPlanner.plan(...)` | selection + manifest + card listing → `SyncPlan` | none |
| `PlanningStep` / `PlanningStepDisplay` (`PlanningSteps.swift`) | the read a drive's sync is on (kind, planning run, start) → whether the sync sheet names it (#301): only once it has run for `delay` (1 s, the one number to change), else `PlanningStep.calmMessage`. A named step that was seen stays for `minimumShown` (0.5 s) if the next one comes sooner, but never into another run or past the last step. `SyncCoordinator.planningStep` changes at once, since it decides which counts are accepted; the sheet's `PlanningStatusView` does the waiting. `ReadCount` gives the Music, Apple Books, Podcasts and Photos reads and the card check their `fraction` and "1,200 of 5,000 photos" (#235) | none |
| `SyncPlan.pathsFreed(by:)` / `reclaimedNames(freed:)` | choices or deleted paths → plain names for songs planned with " (2)" (#61) | none |
| `PlaylistWriter.plan` / `render` / `dropUnchangedWrites` | playlists → file paths and M3U bytes | none |
| `PlaylistWriter.finalNames(for:manifest:profile:keepingOldName:fileExists:)` | planned playlists, once the removals are done → the same with their final paths (#323) | none (asks `fileExists`) |
| `CardOnlyFinder.find` / `markLibraryMatches`, `AudioTagReader.fillTags` | card listing → `[CardOnlyItem]` | reads tags only |
| `SyncSafety.assess(...)` | plan + choices → `SafetyAssessment` (blockers, first sync). Every kind's update counts its old file as freed (`bytesFreedByUpdates`, #337). If it all fits afterwards, the update that's shortest of space while it's copied is a blocker (#369); the space kept free may be used then | none |
| `SyncPlan.copyShortages(freeBytes:skippingThem:)` (`SpaceWhileCopying.swift`) | free space after the removals → the files that don't fit at the moment they're copied, in the executor's order, with how much is missing (#369). Each copy's `replacedSize` comes back only after it. Covers and playlists aren't counted. For `SyncSafety` and `CardRepair` | none |
| `MissingPlaylists.check(plan:selection:snapshot:manifest:profile:)` | plan + the library just read → what would go because Music shows no playlists at all: playlist files, or songs chosen through them; `nil` when nothing would. `AutoSyncPolicy` always stops for it, and Ready to Sync shows its line; it never blocks a sync | none |
| `SyncPlan.isDifferentLibrary` / `DifferentLibrary.applies(missing:onCard:)` | removals with the reason `.notInLibrary` → `true` if they're more than half of the managed songs on the card, and at least 25 (#322) | none |
| `SyncPlan.libraryStopLines(on:)` | the lines for a different library and for no playlists, for `AutoSyncPolicy` and Ready to Sync | none |
| `SyncExecutor.run(plan:manifest:options:onProgress:)` | plan + choices → `SyncReport`; `SyncProgress.itemsTotal` counts only songs, books, episodes, photos and card-only files (not covers or playlists, which come last), so the sheet's "N of M items" matches the preview (#115), and `totalBytesIsEstimate` marks a total that includes photos' estimated sizes | changes the card (guarded), saves manifest (every 30 s, before new covers and playlists, at the end), writes a log |
| `CapacityEstimate.compute(...)` | sizes + manifest + selection → bar numbers and fit verdict; `missing` (`DeviceMonitor.cardMissingFiles`, #397) are recorded files that aren't on the card: not on it, and to add if still chosen; `cardReadable: false` (no access) → only used and free; a `nil` manifest with `record: .reading` or `.unreadable` (`DeviceMonitor.cardRecordState`: still being read, or damaged, `cardManifestReadFailed`, reset wherever the shown card's manifest is cleared) → only used and free, no fit warning, and the bar says **Calculating…** or that the record couldn't be read (#173; `MusicTabCache.Key` includes the state); `mayIncludeOwnMusic` flags ≥ 1 GB not from QueueSync while adding; `overBytes` is what doesn't fit (`shortBy` when it doesn't fit, counting the reserve) and `toAddFittingBytes` the rest of To add (#142); `reservedBytes` is the reserve, the bar's Reserved at the card's end (#256): `freeShownBytes` is free space outside it, `reservedShownBytes` the reserve less what the card already fills of it, `overInReservedBytes` the part of Over drawn as red stripes on it and `overPastEndBytes` the part past the card's end (more than the card holds) | none |
| `AutoSyncPolicy.decide(plan:assessment:answers:hasRecord:startedByYou:on:)` | plan + the player's `AutoSyncAnswers` → apply / up to date / needs review. An automatic first sync always stops when there's something to do (#380); `hasRecord` (the card has a sync record) changes how its reason reads (#297). `startedByYou` is Sync Now on the player's page (#247), with the default answers, so card-only files are left: there a first sync goes ahead, unless the card has a record (synced by Q2 Sync or another Mac) and there's something to do, since what isn't chosen yet would be removed. Blockers, a library QueueSync may not read (`SyncPlan.accessNeeded`, #267), a different Music library (`SyncPlan.isDifferentLibrary`, #322) and playlists missing from Music (`SyncPlan.missingPlaylists`) always stop, and so does a long conversion; removals of what you no longer sync or deleted from the Mac go ahead, however many (#244, #322) | none |
| `AutoSyncPolicy.reasonsToAdd(_:plan:assessment:on:)` | why a sync stopped → the reasons Ready to Sync doesn't list by itself (a first sync, a long conversion), for `SyncCoordinator.reviewReasons` after Sync Now and automatic syncs (#382) | none |
| `AutoSyncAnswers.options(cardOnly:)` | answers → `SyncOptions` for an automatic sync: `applyRemovals` always (#244), the one card-only answer for both groups. A saved answer this version doesn't have, such as 1.0.0's Move to Mac, reads as Leave Them (#347), and its First sync answer is ignored (#380) | none |
| `SyncScript.scripts(in:)` | scripts folder → the user's scripts (#174), in name order | none |
| `ScriptRun.run(timeLimit:)` | one script + `ScriptArguments.make(...)` → `ScriptOutcome`; runs it outside the sandbox with `NSUserScriptTask`. Skip or the time limit only stops waiting: macOS gives no way to end the script | whatever the script does |
| `SyncOutcome` / `SyncReport.outcome` / `DriveSyncResults.outcome` (`SyncResultText.swift`) | how a sync ended → the title the result window and the notification share: Sync Complete, Sync Finished with Problems (it ran to the end with errors), Sync Stopped (an `abortReason`, also when the drive was unplugged) or Sync Cancelled (#282) | none |
| `SyncReport.summary(profile:saysCantSync:)` | a report → the result window's summary line, every kind counted as added, updated and removed (`…Copied` and `coversWritten` are both together, `…Updated` the updated part, #281). Playlists written are left out on a player that imports playlists: `playlistsToImport` counts them too (#276). `saysCantSync: false` when `finishNotes` says what can't be synced (`DriveSyncResult.cantSyncLine`, the same three kinds, #344) | none |
| `SyncNotificationText.finished(_:on:connection:scripts:nextSteps:)` / `upToDate(…)` | results + what became of the connection → an automatic sync's notification text, the connection always before the scripts' problems, which macOS may cut off (#302) | none |
| `DeletedSources(noting:)` / `isDeleted(_:)` | the files a sync copies, noted when it starts → whether one is certainly gone from the Mac, not on a drive that was disconnected: the nearest folder still there must be on the volume the file was on. `SyncExecutor` then skips it (a book whole, before its old files go) and counts it in `SyncReport.deletedSongs`, `deletedAudiobooks` or `deletedPodcastEpisodes`, not in `errors`, so the sync still succeeds (#403). Unclear means no: the copy reports its error | none (asks the file system) |
| `OutOfSpace.message(for:cardRoot:drive:)` | an error → "There isn't enough space on the card." for a full drive, whichever way it was written (macOS has three wordings, one naming the temp file), "on your Mac" when that's the full one, else the error's own description (#273). Only words: `SyncExecutor.isPerSongError` decides what stops a sync | reads free space |
| `FileSizeLimit.of(_:drive:)` / `fat(on:)` (`Core/Device/FileSizeLimit.swift`) | a volume → the biggest file its format holds (FAT: 4 GiB − 1 byte), or `nil` for exFAT and the rest (#278). Carried by `AudioOutputChooser.fileSizeLimit`, `SyncPlanner.plan(fileSizeLimit:)` (which judges `CopyOperation.bytes`, cover included) and `CapacityEstimate.compute`; from `ConnectedDevice.fileSizeLimit`, so only while a card is connected. Items over it are among the **skipped** ones, so a copy on the card stays; `whySkipped(_:)` tells them apart (skipped though nothing else is wrong). `reason` and `shortReason` are the one wording for every kind | none |
| `SyncLog` | writes `Logs/Sync <date>.log` | writes in the app container |
| `ErrorDetail.forLog(_:)` / `detail(of:)` / `posix(_:)` | an error → log text that keeps its domain, code and `NSUnderlyingError` chain (up to four levels), with POSIX errors named, e.g. `[NSCocoaErrorDomain 513 ← NSPOSIXErrorDomain 1 EPERM: Operation not permitted]`; QueueSync's own errors with nothing underneath keep just their description. Used for the log's `ERROR`, `STOPPED` and `._` lines; the `SyncReport` the user sees has `OutOfSpace.message` (#25) | none |

**`SyncOptions`** (the preview's choices): `applyRemovals` (off in plain
`SyncOptions()`, for a card repair; every sync starts from
`SyncOptions.removingWhatsNoLongerSynced`, with it on, as Finder, #244),
`playlistsWereImported` (default off: unchanged
playlists stay in the import folder; auto-sync never sets it), `cardOnlyActions`
(per file: leave or delete; what the executor
reads) and `cardOnlyChoices` (what the preview shows). `CardOnlyChoices` holds
one `GroupChoice` per `CardOnlyGroup` (not put there by QueueSync /
already in library): `.all(action)` or `.individually`, plus per-file
picks kept while a group covers everything. `setCardOnlyChoices(_:items:)`
stores them and recomputes `cardOnlyActions`. `CardOnlyAlbum.group` makes the
preview's album rows (by folder and album tag). `CardOnlyGroup.deleteWarning(for:)`
words the question before a delete: the songs stay in the library if every file
is an extra copy (#220). A row in the list is
identified by its `id`, across sections: `PlaylistRemoval.id` is the file's card
path, as a renamed playlist is also among the writes (#336), and so is
`AdoptOperation.id`, as a song adopted under another name is also among the
moves (#343).

### App (`QueueSync/App`)

| Type | Purpose |
| --- | --- |
| `QueueSyncApp` | Entry point: main `Window`, `MenuBarExtra` (always shown; it's the way back while the Dock icon is hidden), `Settings`. `AppDelegate` keeps the app running when the window closes, asks before quitting while the card is in use (**Quit Anyway** replies `.terminateLater`, and `AutoSyncController.stopWritingToQuit()` cancels a sync or Verify's re-copy and waits, 20 seconds at most, until its record is saved, #153), and adds the sync item (`SyncReviewSetting.menuItemTitle`) and Eject to the Dock menu (`applicationDockMenu`, with the menu bar item's enabled rules). |
| `AppCommands` (file) | The menu bar menus and their shortcuts. A changed shortcut also goes in the user guide's "Keyboard shortcuts". `RefreshTarget` picks what Refresh re-reads from the sidebar selection (Books, Episodes, Photo Albums, the sidebar's Music lists and a player's Music tab, or its General tab with Music on: the Music library; on a player's page, `DeviceTab.refreshKind(for:syncsMusic:)` picks the library of the tab that's really showing, #158, #342); the toolbar button and File › Refresh (⌘R) both use it, so they share a name (#133). On the Connect page, with nothing selected ("Nothing is turned on") and on a player's General tab with Music off, `isHidden`: the menu item dims (#81) and `RootView.refreshItem` makes the button invisible, greyed out and hidden from VoiceOver but keeps it, with its macOS 26 glass capsule hidden (`sharedBackgroundVisibility`; the item's id changes with `isHidden`, because macOS keeps the capsule an item was first drawn with: without that, a button that hid left an empty pill), because a toolbar with no item left gets a shorter title bar and the whole page jumped (#248; measured in a throwaway test app: 32 pt without the item, 52 pt with it, visible or not). View lists only the browsers in `DeviceMonitor.shownKinds`. View's Show {player} (⌘5) and its item per `DeviceTab` (#132) name only the connected card's player: with none connected it's Show Player (the Connect page) and the tab items are left out, as an unplugged player's page can't open and names the Books, Episodes and Albums browsers for their sidebar sections, **Audiobooks**, **Podcasts** and **Photos**, as the menu shows no section headers (#252; never plain **Albums**, which Music's ⌘2 already is, #131). View › Reset Window Layout (`WindowLayoutCommands`, after the toolbar items, #239) puts the main window back as it first opens: its content to `QueueSyncApp.mainWindowDefaultSize` (also the scene's `.defaultSize`), centered on its screen, its height cut to the screen's but never below `mainWindowMinSize` (skipped in full screen); then it removes `MediaBrowserLayout.listWidthKey` (the browsers' list, back to 300), moves the AppKit split view's divider under the sidebar to `RootView.sidebarWidths.ideal` (SwiftUI saves the sidebar's width itself, as "NSSplitView Subview Frames main, …"), lays the window out, and calls `TableLayoutReset.resetAll()` (in `AppKitTableSupport`): `TrackTableView` and `MediaTableView` tables on screen put back their default column order, widths and (song table only) hidden columns, then `sizeToFit()`, which in a throwaway test app matched a first launch's widths exactly once the window was laid out first; a table not on screen does the same as it's next made (`applyIfMissed`, a reset count in UserDefaults against each autosave name's own), so nothing depends on AppKit's saved-column format. Sort order stays. It's dimmed unless the main window is in front. Device, in sections: the sync item, ⇧⌘S, named by `SyncReviewSetting.menuItemTitle` (#247) (and the firmware items); Verify and the data backups; Eject (⌘E), then Show {player} in Finder (#253); New Custom Player… and Edit Players…, which open Settings › Custom Players. |
| `AppNavigation` | The sidebar selection (`selection` is the page showing, which everything goes by; `highlightedRow` is only for the sidebar's list and runs just ahead of it after a click, #407: `SidebarSelection` in Core keeps the two together, and `CATransaction.flush()` on the next main-queue turn puts the highlight on screen before the page is built, since with one value for both it came only after; without the flush it still did about 1 time in 30, measured in a throwaway app on macOS 27; setting `selection` moves both at once), the Q2 page's tab, the selected songs, whether the main window is in front, the search or filter field Edit › Find focuses (`FilterFields`; each browser has its own `FilterField`, since a new one appears before the old one goes, #318), and the General tab section a menu item scrolls to. Owned by `AutoSyncController`. `deviceChanged(to:)` selects a Q2 when it connects and puts its page on General, except a player the browser's player button switched to (`keepsPageForPlayer`, set by `AutoSyncController.switchToPlayer(_:keepingPage:)`, #103): a browser showing stays; leaving the page for a browser keeps `deviceTab` (#123); `reconcile(connected:)` runs when the window appears and selects a connected Q2 the first time (`hasWindowAppeared`, #95: not at launch, since the app can run in the menu bar without a window), later keeping a library row selected. `browsersChanged(shown:hasComparedPlayer:)` (from `RootView`, on `shownKinds`) moves a selection whose browser is gone to the first one still shown (`SidebarItem.browserKind` / `browser(for:)`), else to nothing selected ("Nothing is turned on", `NothingTurnedOnView`), or the Connect page before any player is read (#81). |
| `SupportActions` | Show Sync Logs, Show Card in Finder, the download page, and the About panel's and Help menu's links (`website`, `releaseNotes`, `reportProblem`, `playerReport`, `coffee`): fixed addresses with no user data, from `ProductLinks`. Reports go to the website, which offers GitHub and email, because GitHub's own forms show only a sign-in page to anyone without an account. |
| `AppUpdateModel` | New versions of QueueSync (only with `UPDATE_CHECK`): checks at launch and every 24 hours (after a failure, in an hour) unless turned off, and Check for Updates…, which always answers. Both show `UpdateNoticeView`; an automatic find is shown on every check until the app is updated or the release is skipped (`skippedAppRelease`), after a 5 s settle delay and only once `AutoSyncController.isOccupied` is false (library or card in use, a modal panel, or a sheet in the visible main window), so it doesn't pile onto launch prompts and auto-sync. The menu bar item offers it while `available` is set. |
| `UpdateWindow` | The floating, non-modal AppKit window for that notice, centered over the main window (on screen without one), so it can appear with no other window open and never holds up a sync or quitting. Takes the keyboard only when you asked for the check. |
| `DockIconController` | Hides the Dock icon (`.accessory` activation policy) while the main window is closed and brings it back (`.regular`) in `showMainWindow()` or when the window becomes main. `keepBehind` orders a just-opened main window to the back without activating the app, and `bounce(untilActive:)` bounces the Dock icon (`requestUserAttention`: `.criticalRequest` until the app is active, or `.informationalRequest` once), both for `AutoSyncController.needsAttention`. Settings, the sync sheet and alerts don't count. AppKit bounces the Dock icon by itself when a sheet opens in an inactive app, so an automatic sync that needs nothing from you (`SyncCoordinator.isQuietAutomatic`, cleared by a review stop, a failure or `close()`) keeps its sheet hidden until QueueSync is active (`RootView.showsSyncSheet`, #128); `isPresentingSheet` itself is unchanged, so the player queue still waits on it. The help window and About panel keep the icon until they close. `openSettings` (the menu bar's Settings…) brings the Dock icon back while Settings is open, since an app without one can't reliably bring Settings to the front; it hides again when Settings closes with the main window still closed. `menuBarImage` is the menu bar item's icon and the notice's: the app icon's sound wave, drawn in code as a template image (#123), with five bolder bars so it's about 16.5 pt wide like the other menu bar icons (#125); the app icon (`Scripts/make-app-icon.swift`) uses the same five-bar wave; `MenuBarLabel` swaps in the `arrow.triangle.2.circlepath` symbol while a sync runs. A `CloseProxy` stands in front of SwiftUI's window delegate to answer `windowShouldClose` and show the "Still in the Menu Bar" notice (Keep in Menu Bar / Quit QueueSync / Don't show again, saved as `showMenuBarCloseNotice`; Settings › Messages › "Show Menu Bar Tip Again" turns it back on); every other delegate call is forwarded to SwiftUI's. |
| `LibraryModel` | Loads the snapshot for the UI. Read when the window first shows and when the Q2 connects, with Music on, and when the player's Music tab opens, on or off, if it hasn't been read; never at app launch. Every way to `ITLibrary`, the artwork readers included, goes through it and waits for `MusicAccess`: `load()` does nothing while access was never asked for, since opening the library brings up macOS's question (#274). `listedSnapshot` is what the lists show: `nil` without access, even if an earlier read left a snapshot. |
| `MusicAccess` | Permission to read the Music library, owned by `LibraryModel`, shaped like `PhotosAccess`. MusicKit's `MusicAuthorization.currentStatus` tells "never asked" from "refused" without asking, for the same permission `ITLibrary` needs; `LibraryModel.allowAccess()` calls `request()`, then reads. A running app keeps the status it first read even after the switch in System Settings changes, but a read follows the switch, so each read's outcome sets `status` (`readEnded(refused:)`): Check Again just reads, and access turned off while QueueSync runs is noticed at the next read. `LibraryError.opening` tells a refusal (Cocoa 4097) from another failure, such as a missing drive (OSStatus 7011, #286). `LibraryNotReadView` shows Allow Access, the refused page (#304), reading, the error or an empty library, on the player's Music tab and in the Music browsers. Tested in a small test app on macOS 27 with local signing, where a rebuilt app counts as new, so it asks again. |
| `SongFoldersAccess` | Permission to read songs outside `~/Music` (#284), owned by `LibraryModel`: a list of read-only bookmarks (`songFolderBookmarks`), like `BooksAccess` but several. `renew()` tries them again at each library read, as a drive can be connected later, with `.withoutMounting` and `.withoutUI`: resolved the usual way, a bookmark attaches an ejected disk image again. Holding access doesn't keep a drive from being ejected. `allow(for:library:)` opens at the place with the most songs, then opens one song in each place inside what was chosen, off the main thread, so macOS's own question comes up while the user is there (#361). After Don't Allow nothing is remembered. It tells `SongAccess.shared` what's allowed, with the places opened (`openedSongPlaces`). |
| `DeviceMonitor` | Watches mounts (NSWorkspace), reads the connected drives' free space again when QueueSync becomes active (`refreshFreeSpace`, #272: macOS doesn't say when files on a card change), recognizes the Q2 by UUID + bookmark, first-connection flow (`confirm` with an Open panel, one per drive for a player with two; `pendingSiblings`, `pendingSetUpSibling`; setup is one drive at a time: while a player is connected, a new drive that would ask (other than that player's own other drive) goes in `postponedVolumes`, the sidebar's waiting list, until the player is gone or the user clicks Set Up…; `waitingSymbolName(for:)` gives a waiting row its matched player's icon; the waiting drive is matched by `id`, not `==`, since free space differs between reads), eject, per-device settings (firmware, auto-sync, album covers and the firmware update state are player-wide: `updateConnectedDevice(playerWide:)` copies them to the player's other saved drives; `confirm` puts a new drive in its saved sibling's player group), `connectedDriveLines` and `otherPlayersVolumes` for the sidebar, card manifest for the capacity bar. The one player the sidebar's browsers follow (#81): `comparedDevice` (`ComparedPlayer.choose`: connected, else `comparedVolumeUUID`, saved in UserDefaults, set on connect and by the sidebar's "Comparing with" menu, now the button right of each browser's title, `browserTitle(_:subtitle:devices:)` in `ComparedPlayerToolbar` (#103: the window's own title is left empty, so the browsers' buttons stay at the trailing edge beside Search, and title, subtitle, a divider and the button are drawn in one `.navigation` item; with players plugged in the menu switches between them through `AutoSyncController.switchToPlayer`, with none it sets `comparedVolumeUUID`; greyed out with nothing to choose), `pickablePlayers`, else the most recently read), `referenceContents` (its record only, `nil` when it has none), `referenceProfile`, `shownKinds` (kinds turned on for it, Music included) and `wantsMusicLibrary` (Music on for it, or ticked on the connected player's Music tab: `RootView` reads the Music library only then, and `AutoSyncController` on connect only with Music on). The connected player is `connectedDrives` (one drive for most players; a player with several connects every mounted drive of its group, in the definition's order, and a drive mounting later joins without counting as plugging in) plus the drive showing; `connected` is the drive showing, which most of the app works on. `showDrive(uuid:)` shows another drive without reconnecting; each drive's unapplied edits stay its own. `onDeviceConnected` fires once per player, after its drives are in, and only for a plug-in: none of its drives was among the set-up drives mounted at the last refresh (`seenDriveUUIDs`), so `switchTo` and another player being unplugged don't run the connect behaviour (#85). A set-up player plugged in while another shows (or at launch, beside the one that connects) fires `onOtherPlayerPluggedIn` once per plug-in, with its first mounted drive; `mountedPlayers` lists every plugged-in set-up player by `playerKey` with its drives. `eject()` unmounts every connected drive; a drive that fails gets its access back and the error names it. A connected card that misses a volume read (busy mid-sync when another drive unmounts) stays connected while `statfs` still shows it mounted (`isStillMounted`). Connecting saves the volume's current name; a card renamed while connected is reconnected through its bookmark, because its mount point moves with the name (this doesn't count as a new connection, so auto-sync isn't run). |
| `SyncCoordinator` | Sync state machine (idle → planning → preview → running → finished/failed); automatic mode consults `AutoSyncPolicy`. One sync goes through every connected drive of the player (`DriveSyncQueue`), showing each on the player's page while it syncs, each with its own preview (or auto-sync's decision; a drive up to date goes on to the next, "Next Drive" in the preview), one log with a section per drive (`SyncExecutor.logSection`, `continuingLog`), and one result listing every drive (`results`). `prepare(…review:)` false is a sync started with Sync Now (#247, `SyncReviewSetting`): after planning, `decideWithoutReview` runs `AutoSyncPolicy.decide` with `startedByYou`, applying straight away or stopping at the preview, whose warnings then start with why (`reviewReasons`, without what's listed there already; the same after an automatic sync, #382). After an automatic sync or one without the preview (`finishedWithoutPreview`), the result says how many card-only files are left to review (`DriveSyncResults.cardOnlyReviewLine`, #226; `cardOnlyNotificationLine` words the notification; the way to review them is `SyncReviewSetting.howToReview`), then each drive's `DriveSyncResult.notes`, recorded by `finishNotes()` from that drive's preview: what's also chosen for another drive (once per pair), `PhotoPlan.limitLines`, and `DriveSyncResult.cantSyncLine` for songs and audiobooks that can't be synced, each but the overlap prefixed with the drive's name on a player with several. A drive that stops ends the sync. `cardDisconnected(volumeUUID:)` (from `DeviceMonitor.onDriveUnplugged`, called before another player takes over the window) fails planning or the preview of the drive syncing, or stops its copy and marks the report as disconnected; `finish` only updates the drive's record while it's still the one showing (#98). |
| `AutoSyncController` | When the Q2 connects: ask (notification), sync automatically, or nothing; turns outcomes into notifications; firmware checks; tells you about a new Q2 needing setup. Connect, setup and eject notifications are only posted while QueueSync isn't in front (`isInFront`, checked 1.5 s after the event so a launching window counts; for a successful eject, checked before ejecting, since another card taking over can bring the window forward), and notification permission is requested only when one is posted. Everything that needs your input (an auto-sync `.needsReview` stop, the pending firmware question, a new Q2 to set up, a finished sync with card-only files) goes through `needsAttention`, one rule for all (#76): in front, nothing extra; in the background, `prepareMainWindow()` (Dock icon back, a closed window reopened behind other windows via `DockIconController.keepBehind`) plus the notification, and a Dock bounce when `NotificationManager.canShowAlerts()` is false (notifications off or style None): until QueueSync is active for the blocking cases, once for card-only files (`blocking: false`). It never activates the app: since macOS 14 activation is cooperative, and taking focus isn't Mac behaviour. `showMainWindow()`, which does bring the app forward, is only for something you just did (menus, notification buttons, a manual Sync). Several players (#85): `onOtherPlayerPluggedIn` either queues the player in `PlayerQueue` (Sync Automatically), posts its own Connected notification (Ask Me) or does nothing; `runQueueIfFree()` switches to the next queued player and runs `deviceConnected` (firmware question first; with players ready to sync waiting, a due firmware question goes back in line as `.firmwareQuestion` instead, #99; a `.review` turn starts an automatic sync again, which stops for you) when `isQueueBlocked` is false: nothing using the card, no sheet, and no automatic sync between being decided and started (`isStartingAutoSync`, since asking notification permission can take a while). Otherwise `watchCard()` waits with `withObservationTracking` on `isCardInUse()` and `isShowingSheet`, so every card tool and sheet counts without hooks of its own. A successful automatic sync closes its result sheet when someone is waiting, extra files or not (`closeResultForNextPlayer`, also after a stopped or failed automatic sync, #95, or when the player is unplugged during its eject countdown). A result left open by an earlier sync (`SyncCoordinator.isShowingOldResult`) is closed by `closeOldResultForAutomaticSync()` only when an automatic sync needs its place: in `startSync(automatic: true)`, when a player joins the line, and for a notification's Sync Now; not in `runQueueIfFree()`, which also runs as a sync ends, so a sync you started keeps its window. Already Up to Date is the `.preview` phase, like Ready to Sync, and counts as an old result only when nothing would be lost (`isPreviewOnlyUpToDate`): `SyncPreview.isUpToDate(for:)` (the sheet's own test), every library read, no review stop, no next drive, and no After script, which runs on Done. Extra files don't keep it open. A review stop leaves its preview, so the queue waits. The sidebar's click on another player goes through `switchToPlayer`, which asks the pending firmware question (`isAskingAfterSwitch` keeps its answer from running the connect setting, #96). Sync Now while blocked queues the player with reason `.syncNow`. |
| `NotificationManager` | Posts notifications; handles Sync Now / Eject / Verify Files / Open / Stay Connected buttons (Stay Connected and Eject Now on `postEjectCountdown`, #126) (Sync Complete with card-only files gets Open as well, category `SYNC_FINISHED_REVIEW`). `canShowAlerts()` says whether a notification would actually appear. A notification about one player carries it (`NotifiedPlayer`: volume UUID and name, in `userInfo`) and has an ID of its own per player (`connected-<uuid>`); `onAction` passes it back, and `AutoSyncController.handle(_:for:)` acts on that player, switching to it first, or posts a note (`postNote`) when it's unplugged or the card is in use. Finished and review notifications are about the player `startSync` began on (`SyncTarget`); its name is the notification's subtitle, a line of its own, unless the title has it (#302). |
| `FirmwareModel` | Firmware update-notice check state (opt-in with one switch for all, at most daily, cached). Checks every firmware in `InstallableFirmware.watched(by:)`: a release feed and the `firmwareUpdateCheck` extension (`withUpdateNotices`), run by at least one saved card (#84), today Q2 Pod. `AutoSyncController` supplies `watchedFirmwares` from `DeviceMonitor.knownDevices`. Keeps the latest release and the last announced tag per firmware, keyed by `InstallableFirmware.updateKey` ("player/firmware"); `latest(for:)` and `status(for:profile:)` look up the player's own. A firmware never checked (a newly added player's) is checked at its next connect, inside the day. Stock isn't checked; a feed without the extension (Sonix) is install-only. |
| `FirmwareInstaller` | Install sheet state and pipeline: find the Q2 Pod offer, download (`FileDownloader`) or use a chosen file or the saved stock copy, unzip, compute the SHA-256 and compare it with the release's digest, inspect with it (off the main actor; a chosen file may also be confirmed by the latest release's digest), save stock to `SavedStockFirmware`, check free space, `CardFileSystem.placeFirmwareUpdate`, then remember `pendingFirmwareInstall` and ask on the next connection whether the Q2 installed it, once per plug-in: `PendingFirmwareQuestion` (Core) remembers players asked, by `playerKey`, until `playerPluggedIn` (from `AutoSyncController` on a plug-in, the showing player's or another's), so switching back after Not Yet doesn't ask again (#101). Before Q2 Pod with no stock saved, the `.stockFirst` step saves a chosen stock file (or is skipped; "Don't ask again" sets `extensions.firmwareInstall.stockQuestionOff`, player-wide, and `begin` skips the step while `KnownDevice.asksForStockFirmware` is false). The step is the only place stock is offered, for every player: setup doesn't ask (#94). Where the stock source has a `knownFiles` entry with a `url` (`FirmwareSource.directDownload`, the R1's stock 1.6), `downloadStock()` fetches it with `FileDownloader` (progress in `stockDownloadFraction`), refuses a wrong size (`FirmwareImage.checkDownloadedSize`), then checks and saves it like a chosen file (`saveStock(file:)`); closing the sheet cancels it (#93). |
| `CardVerifyModel` | Verify Card sheet state: check in the background, make failures again with `SyncExecutor`, then check those once more. Reads a library only for a kind that needs it (files without a stamp, or to fix), and never one QueueSync wasn't allowed to read yet, which would bring up macOS's question (#313). |
| `SyncScriptsModel` | The user's scripts and when each runs (#174), for Settings › Scripts and `SyncCoordinator`. Its folder, `~/Library/Application Scripts/<bundle id>/`, is the only one a sandboxed app may run scripts from; QueueSync can read it but not change it. A script's choice is forgotten once it's gone from the folder. |
| `PodDataModel` | Back Up Now, backups list, restore. |
| `DriveIdentityReader` | Reads a volume's USB/disk identity for `CardConnection`, including the USB location ID and serial number for `DriveSiblings`. |

### Views (`QueueSync/Views`)

> **Rule for every browser and every new media type: copy the Music
> browser, don't design a new one.** Same layout, same look, same parts,
> so nothing has to be redone later for speed or consistency:
>
> - **Layout:** list on the left, items on the right, Info panel on the
>   far right (Artists/Albums/Genres/Playlists › songs, Shows › episodes,
>   Authors › books, Albums › photos). White lists; only the app's
>   sidebar is gray. Both panes fill the height.
> - **Toolbar and title:** "<Category>" with "As of <date>" under it
>   while the compared player is unplugged, a divider and that player's button to its
>   right, in one toolbar item at the left (`browserTitle`, #103); Refresh <Library>, <Item> Info (⌘I) and Search (⌘F) at the right; double-
>   click or right-click › Show Info opens the Info panel.
> - **Marks:** the "On …" column ("On Q2" for a Q2) is the icon alone, as in Music: green
>   check, teal half circle, grey arrow, or a dash for not chosen
>   (`TableIcon`). No text labels in the column; words go in the Info panel.
>   The list on the left shows the Q2 state alone: no can't-copy lock
>   (that's on the items and in the footer).
> - **Icons in the list on the left: kinds only.** A row gets an SF Symbol
>   only when the list mixes kinds of row and the icon says which kind:
>   Playlists (list, gear for smart, folder), Photos albums (Favorites,
>   Hidden, Media Types, your albums). Lists of one kind (artists, albums,
>   genres, authors, shows) have no icons, not even a generic one. The icon
>   replaces a kind subtitle (no "Smart Playlist" line); name the kind in
>   `GroupRow.symbolHelp`, the icon's help tag. Pass
>   `GroupRow.symbol`; `GroupTableView` then gives every row the icon slot
>   so titles line up. Artwork, if ever, would replace the symbol, not add
>   to it.
> - **Playlist counts:** every entry, repeats included, as in Apple Music
>   (`GroupRow.countsRepeats`, #218). Totals of what's chosen or copied, and
>   the marks, count each song once.
> - **Sidebar footer:** in `SidebarStatusBox`, headed "<Kind> on This Mac";
>   then "<count> · <size or groups>", read time, "OK to sync", like
>   `LibraryStatusView`.
>
> **Build lists on the shared AppKit tables, never SwiftUI `Table` or
> `List`.** A library list
> can be thousands of rows, and SwiftUI hosts a view per cell; that hung
> the app twice (songs, then All Photos). So a browser is a list on the
> left in `GroupTableView` (an "All …" row first, then the groups, with the
> On Q2 check and a count), items on the right in an `NSTableView` built
> like `TrackTableView` (or `MediaTableView`, below), with cells from
> `AppKitTableSupport.swift` (`TableCells`, `TableIcon`), and derived marks
> and lookups kept in a cache keyed on the library read and the Q2 record
> (`MusicTabCache`, `PhotoBrowserCache`), not worked out on every redraw.
> The "On …" column is the icon alone, as in Music: check, half circle,
> arrow, or a dash for not chosen. Extend these shared pieces rather than
> writing a new kind of list. Books, Episodes and Photos show their items
> in `MediaTableView`, one generic `NSTableView` whose columns
> (`MediaColumn`: title, widths, sort, cell) each browser supplies, so a new
> media type adds columns rather than another table. `MediaTableView` puts
> the columns back in the given order after AppKit restores the saved ones
> (a column added later would otherwise come back last), and shrinks them
> to fit whenever they're wider than the pane: on its first width, when the
> pane narrows (the info panel opening) and when a hidden column shows
> again. It never widens them. A list that needs
> grouping passes `GroupTableView.headings` (heading rows, keyed by the
> row each comes before: the Photos album list's "Media Types" and "My
> Albums"); headings are never folded away. Items without files (photos)
> pass `files: nil`, which drops Show in Finder and Copy Path
> (`CopyPathItem`) from the menu. The Music, Books and Episodes browsers keep
> `AppNavigation.selectedFiles` for File › Show in Finder (#317). On Q2
> columns are 48 points wide at least, so the header never truncates.

`RootView` (sidebar + detail, sheets; other set-up cards and waiting drives share one sidebar row, `OtherDrivesSidebarRow`, there only when it has a line, as macOS makes every sidebar row at least 32 pt tall; for a player with more than one drive the connected row shows the player's name and that row starts with its drives, indented: the one showing, others connected (click to show), and the rest greyed, not connected or not set up; the player's row is tagged `SidebarItem.device(player:)` with its `playerKey`, so showing another drive keeps its page and tab), `PinnedSidebar` (keeps that sidebar from being collapsed, through the AppKit split view; there's also no toolbar button or menu item for hiding it), `WindowMinimumSize` (keeps the main window at least `QueueSyncApp.mainWindowMinSize`, 1280 × 638 below the 52 pt toolbar, a 690 pt window that fits a 13-inch MacBook Air at one step larger text, with an AppKit constraint on its content view, not a SwiftUI `.frame(minWidth:minHeight:)`: that frame takes on its content's width, and while an info panel slides in SwiftUI's split view reports its width plus the panel's, so the content grew past the window and pushed the sidebar out of view until the slide ended, #228), `DeviceView` (header, General/Music/Audiobooks/Podcasts/Photos tabs,
`DeviceGeneralView`; its buttons stand alone, with no sentence beside them: what each does is in its help tag, and footers are one line, with detail in their help tags (#241); the Auto-Sync footer and **Advanced…** row show only while it's Sync Automatically; **Sync Complete** under it holds one switch, the opposite of that window's **Don't show these steps again** (#290); its **Forget This {player}…** isn't greyed out while the card is in use, since every card tool covers the window with a sheet (or blocks it, like the Q2 Pod backup), but the confirmation dialog's Forget does nothing while `AutoSyncController.isCardInUse()`, as a sync can start from the menu bar while the dialog is open (#202); it calls `DeviceMonitor.forgetConnectedDevice()`, which forgets every drive of the player, the connected ones and its `RememberedCard`'s, through `DeviceStore.forget(uuids:)` and drops each drive's contents record, like Settings' Forget… (#203); `DeviceHeaderView` shows its "Q2 Pod … is available" link on every tab, General too, so the header keeps one height and the tabs don't move when you switch), `UpdateNoticeView` (a new version, up to date, or a failed check), `DeviceMusicView` (selection checkboxes in `ChecklistTableView`, an AppKit
table like the browser's, shared by the Q2 tabs: each tab maps its items into `ChecklistRow`s (title, a leading symbol, right-hand `ChecklistColumn` texts (grey figures, or `isText` for an author or folder), `sortValues` for columns whose text doesn't sort right (counts, sizes, dates), a coloured note in a last column, shown as the tab's `ChecklistNoteColumn` says: `.words` (always, titled Note, 150 pt) on lists that can have notes, Books and Episodes, so it doesn't come and go with the rows or a search; `.icons` (always, 22 pt, untitled) on Photos albums when the player has a per-album limit; otherwise `.whenNeeded`, only while a row has one (#250), dimmed rows (text columns in `disabledControlTextColor` like the title, grey ones at half opacity, so they match, #224), headings by the row they come before; a subtitle only for Photos albums' folders, like the Photos browser) and names each column's header; with `isSortable` (every list but Photos albums) a header click sorts like the browsers' `MediaTableView`, text by `SortKey.order`, each heading's rows on their own, ties in the given order, not remembered; a row's `placeholderColumns` (Unknown Author, in the Authors list's name and the Books list's Author column) are grey and sort last both ways; the Photos album list keeps Photos' order like the Photos browser's `GroupTableView`; the tab decides what a ⌘-click covers, since the table only reports the clicked row and that ⌘ was held; Music maps its `TrackGroup`s with the song count (and an Artist column for albums, Folder for playlists; the table has an `.id` per section since their columns differ) and ⌘ covers every row shown; under "All music" Music shows the same bar and lists, every row ticked and the table disabled (`isEnabled: false`), the bar's titles without counts since the saved ticks aren't used, like Audiobooks under "All" (#249); `DeviceAudiobooksView` has an Authors | Books segmented bar under "Selected audiobooks" (copying Music's section bar; hidden under "All", which shows the dimmed books); Authors maps `AudiobookAuthors.groups(for:)` (Core, shared with the Books browser: `"author:"` + `Audiobook.authorKey`, trimmed and lowercased, Unknown Author last with key `""`) with a book count, ticks saved in `AudiobookSelection.authors`, and `isChosen` (book ID or author key) is the one rule the planner, capacity, health check, footer and On Q2 marks use; a book chosen through a ticked author is ticked and dimmed in Books, with a tooltip naming the author, like a rule-picked episode, and ⌘-click leaves it (#127); the bar's Books count is `books(from:)`, the footer's count (#116); the Music section bar's counts and its Deselect All count only ticks with a row, `SyncSelection.ticksInLibrary` (Core; saved ticks for items no longer in the library stay saved, #175), and the Authors count only authors with a book; every tab's footer has a Deselect All like Music's, shown under Selected when something listed is ticked (a book or author, show or downloaded episode, or album still there; it still clears the rest, #175); the orange note counts only those too (`NothingToSync`, below) (Podcasts clears hand-ticked episodes always and ticked shows under selected podcasts, the rule's picks stay; Music's hover text now says "this tab", #128); the box's accessibility label is the row's title, the separate label beside a symbol isn't an element (#109); a no-results view fills the list's space so the footer stays down (#120); each list's table has its own `.id` since their columns differ; Books maps each book with Author (`Audiobook.displayAuthor`), Length and Size columns, a note for why it can't be synced (`TrackAvailability.nsTint`, the AppKit twin of `tint`), else "Too big to play" (`Audiobook.hasTooBigPart`, a part of `tooBigPartBytes`, 2³¹, or more) or "May be too long" (`hasLongPart`, a part over `longPartWarningSeconds`, 24 h; both Q2 Pod's limits, #144, also shown in Book Info; the book still syncs), rows that can't be synced dimmed, and ⌘ covers every book shown; `DevicePhotosView` maps albums in `PhotoBrowserCache.listOrder` (not sortable) with the kind's symbol, the folder path as subtitle, a plain count, an orange triangle past `PhotoPlanner.maximumPerGrid`, "Media Types" / "My Albums" headings and a tooltip on Hidden, and ⌘ covers that heading's group, or every album shown for Favorites, Recently Added and Hidden; summary bar; the "Choose what to put on your Q2" line wraps with `frame(maxWidth:)`, not `fixedSize(vertical:)`, which made the page overflow the window on a new card; the line stays laid out but goes invisible once something is ticked, so the list doesn't jump up),
`DevicePodcastsView` (the Podcasts tab, like Finder's (#90): "Automatically copy [`PodcastRule`] episodes of [all / selected podcasts]", then a Shows | Episodes bar over one `ChecklistTableView`, copied from the Audiobooks tab's Authors | Books; the bar only shows under selected podcasts with Automatically copy on, otherwise Episodes alone; Episodes is one flat list, newest first, with Show, Date, Length (`PodcastEpisode.durationSeconds`, from `ZDURATION`; 0 when the database has none, and the footer adds them up like the Audiobooks tab's, #110) and Size columns (like Books' Author column; sorting by Show groups them, ties keeping the newest-first order), rule-covered episodes ticked and dimmed, the rest hand-tickable into `PodcastSelection.episodeIDs`), `PodcastBrowserView` + `EpisodeInspectorView` (the sidebar's Podcasts › Episodes: shows in `GroupTableView` with All Episodes first, that show's episodes in `MediaTableView` ("EpisodeTable" autosave; the Show column only under All Episodes), and Episode Info, marked from the Q2's *applied* settings by `PodcastMarks` and kept in `PodcastBrowserCache` (keyed on `PodcastLibraryModel.loadCount` and the Q2's record and settings); `PodcastStatusView` is its sidebar footer), `AudiobookBrowserView` + `BookInspectorView` (Audiobooks › Books, built the same way: authors with All Books first and Unknown Author last, `AudiobookBrowserCache`, "BookTable" autosave, the Author column only under All Books; under a search both browsers list only the found books' authors or found episodes' shows, counted by `Values.groupMarks(for:)` from the found items, #118), `MediaTableView` (the shared item table for those two and Photos; columns drag into a new order (saved by AppKit's autosave) and its header menu shows or hides any column but those marked `canHide: false` (Title, Name, and On Player, #243), as `TrackTableView`'s does (#233; its menu leaves out Title and On Player); the user's hidden columns are saved apart in `UserHiddenColumns` ("hiddenColumns <autosave name>"), since the app also hides Author and Show itself (`hiddenColumns`), and a column is hidden if either hides it; a column the app hides just now is dimmed in the header menu; until the user shows or hides a column nothing is saved and the `hiddenByDefault` columns are hidden; Reset Window Layout clears `UserHiddenColumns` too, back to those defaults (`TableLayoutReset.applyIfMissed` returns whether it reset); an On Q2 column with `sortsByPlacement` sorts by `TrackPlacement.order` (on the Q2, next sync, not chosen, can't sync, no record), as does `TrackTableView`'s, and re-sorts when the marks change (#122), or when the same IDs come back with new details (a book re-added in Apple Books, so `Item` is `Equatable`), keeping the selection (#146); whenever its clip view changes size, columns wider than it are shrunk with `sizeToFit()` (`TableColumnFit.shrinkToPane`, #102), never widened, so saved widths otherwise stand; `TrackTableView` (its Year, Size, Bit Rate, Kind, Plays and Date Added columns, like File, are `hiddenByDefault`, from the library's `Track` values as Song Info shows them, a missing value sorting as the smallest) does the same, and also after its header menu shows a column, since an inset table wider than its pane draws square, edge-to-edge rows (#106, from Q2-Sync#164); `MediaBrowserSplit` lays out every sidebar browser, Music (`LibraryCategoryView`) included, so they share one split (hand-drawn, no `HSplitView`, which halves the space when it first appears): the list opens at 300 and drags up to 560, one width for all four browsers (remembered under "browserListWidth", so switching browsers doesn't move it, #231; the old per-browser keys are unused), never narrower than its own columns at their minimums, which `GroupTableView` reports through its `onNarrowestWidth` (capped at 400 so the window's minimum always fits), so the list is never cut off (#230); the list doesn't give way when an info panel opens (#234): the table narrows instead and, once narrower than its columns, draws square rows and scrolls sideways, as in Apple Music; the table gets no SwiftUI minimum beyond 220, since one as wide as its columns (All Episodes, about 630 points, with Episode Info open at the window's minimum) made SwiftUI widen the window when the panel opened (#229); when a table becomes wider than its pane, `OverflowFlash` (in `AppKitTableSupport`, called from `TrackTableView`'s and `MediaTableView`'s pane-resize handlers) flashes its scroll bars once, so the sideways scroll is noticed with scroll bars shown only when scrolling (#234; tried in a throwaway app first: without the call nothing shows); the Books and Episodes tables' Size column is `hiddenByDefault` (shown from the header menu, as the songs table's File column is), which keeps them narrow enough for the window's minimum with an info panel open (#229); sizes are also in Book Info and Episode Info and on the player's tabs; Photos has no file size column (its Size is pixels); `GroupTableView` refits the same way when its clip view changes size, so an always-shown scroll bar (System Settings › Appearance › Show scroll bars › Always) narrows the name column instead of covering the count; its name column's minimum is 80, low enough that "On …" and the count still fit when the list is dragged to its narrowest (#211); its count column is as wide as its header title; its columns are "On …", name, then count, "On …" first as in every table on the right, so an info panel never pushes it out of view (#242), and can't be dragged or hidden; only the name column autoresizes (uniform style, the others' `resizingMask` without `.autoresizingMask`): with "On …" first, the first-column-only style widened the count instead (throwaway app); its update finds the name and count columns by identifier; its three columns sort by their headers (#104, from Q2-Sync#163): name keeps the list's own name order (reversed descending), "On …" by `GroupMarks.order` (all on the player, partly, next sync, not chosen, nothing copyable, no record), the count by number, ties in name order (`GroupListSort`), each Photos heading's section sorted on its own; the Author column sorts by `Audiobook.authorOrder`, Unknown Author last (#106); `TableIcon.item` makes their On Q2 icons, and `TableCells.icons` draws every "On …" cell (songs, books, episodes, photos, the left lists): icons at the cell's left edge under the left-aligned header, the songs' converted icon 4 points right of the first; `OnPlayerColumn.setTitle` sizes the column to its icon plus `sortArrowRoom` (20; 12 cut "On Player" to "On Pla…" once sorted, drawn in a throwaway app), at least `minimumWidth`, as does `GroupTableView`'s count column; and `GroupTableView`'s `countTitle` names its count column; the group list shows the Q2 state alone, no can't-copy lock: that's on the items and in the footer; a group with Q2 marks and nothing on the Q2 or coming shows the items' dash placeholder, #108),
`DevicePhotosView` (the Photos tab: source menu, hidden by `showsSourceMenu` while Photos is the only source, All or Selected albums, the options, albums in `ChecklistTableView` in the Photos browser's order, the search field alone above them as on Audiobooks and Podcasts without their bar, and a footer with no library total, which the sidebar's On This Mac box has (#249); loaded only when the profile has a Photos folder and photos are on, since a big library is slow to read), `PhotoBrowserView` (the sidebar's Photos › Albums: albums in `GroupTableView` (All Photos first, `PhotoBrowserCache.listOrder`, "Media Types" and "My Albums" headings, `PhotoAlbumKind.symbolName` / `kindName` for the icons, album marks from `PhotoMarks.groupMarks(of:)`) and that album's photos in `MediaTableView` (SwiftUI's `Table` hung on All Photos' thousands of rows; oldest first, "PhotoTable" autosave), marked by `PhotoMarks` (kept in `PhotoBrowserCache` with the lookups until the library is re-read or the Q2's record or settings change, like `MusicTabCache`: the marks plan the whole library, so working them out on every click made album clicks lag), with `PhotoInspectorView` for Photo Info (⌘I, the `offersPhotoInfo` focused value); reads the library only if it hasn't been read, Refresh Photos re-reads; `PhotoStatusView` is its sidebar footer),
`CapacityBarView` (its part widths come from `CapacityBarLayout.widths` in Core, which makes the parts and gaps add up to the bar's width exactly, taking the 2-point slivers off the widest part, and the bar is clipped at its own size; explanations are `.help` tooltips on the legend items, not rows under it; only things to act on, the can't-read note and the fit warnings, show below; the space the player keeps free is a striped **Reserved** part at the card's end, always in the legend (`Stripes`, a clipped `Canvas`, #256); the legend's gaps shrink (`ViewThatFits`) before it wraps, so the bottom row doesn't move when Revert appears (#273); what doesn't fit is red **Over**: red stripes over the left of Reserved for what reaches into it, and a solid part past the card's end only for what's more than the card holds, its tooltip and VoiceOver label on the solid part, or on the stripes when there's none; a part's legend size can differ from its width (`legendBytes`: Reserved and Over give their whole size), and To add shrinks to what fits, #142; a sync removes before it copies, so `CapacityEstimate` counts deselected space as free, and Not selected, then To free, give up what To add takes beyond today's free space outside the reserve (`deselectedShownBytes`, `toFreeShownBytes`), so the parts add up to the card, #241), `SyncSheet` (`PlanningStepLayout`: every step before Ready to Sync and the scripts at one fixed size, 280 pt wide, with a hidden copy of the tallest step, a first Photos read with its note, reserving the height, #232; `PlanningStatusView`: "Getting ready to sync…", or the step that has run for a second, #301; `SyncPreviewView`, `SyncProgressView` (the copy's horizontal bar, kept for its estimate and current file),
`SyncResultView`), `ProgressRing` (#232: the ring for every read with a count, a grey track and an accent arc from 12 o'clock, 64 pt with its percentage in `ReadingProgressView` (sync sheet, `PhotoReadProgressView`, `AudiobookReadProgressView`, `PodcastReadProgressView`, `LibraryNotReadView`), 22 pt in `SidebarReadingStatus` (the Music, Audiobooks, Podcasts and Photos sidebar footers, #235); a spinner in its place until there's a count; the player page's footer keeps its text), `NumberedSteps` (the next-steps list in the sync result
and Install Firmware sheets), `NewDeviceSheet`, `WelcomeSheet` (#108: three pages, worded by
`WelcomeWording` in `Core/Players` (it names makers, which `WordingTests` bars from views); every page is
laid out and one is visible, so the sheet keeps one size. Shown until `acknowledgedLibraryNotice` is set, with
**I Understand** the only way out; Help › Welcome to QueueSync opens it through
`AutoSyncController.showWelcome()` and `AppNavigation.isShowingWelcome`, which counts in `isShowingSheet`, so
waiting players wait, and `RootView` closes it when another sheet or an error is due),
`BrowserTips` (#108: the one-time TipKit tips, `ChooseContentTip` on the player page's tabs (`DeviceView.offersChooseTip`:
General showing, `DeviceMonitor.hasNothingToSync`, card writable), `SyncButtonTip` on `DeviceSyncBar`'s Sync or Apply button
(#247, `offersSyncTip`: card writable, not syncing, no sheet; above the button, `TipAnchor.edge` `.maxY`), which waits for
`ChooseContentTip` and skips the daily spacing (`Tips.IgnoresDisplayFrequency`, checked in a throwaway test app with
`.daily`: held back without it, shown with it), `OnPlayerColumnTip` on the "On …" header of the first browser opened, one tip for all (#317)
(`GroupTableView.offersColumnTip`) and `SwitchPlayersTip` on `ComparedPlayerToolbar`'s button (`TipAnchor`),
all shown by `TipPresenter` in a transient `TipNSPopover`: it waits until the main window is in front with no
sheet, a click elsewhere closes the tip and still does what it clicked, and closing it any way marks it seen. The tip's ×
only marks it closed in TipKit, so `TipPresenter` watches `statusUpdates` and closes the popover itself. Switch players
waits for the column's tip (`TipAnchor.after`, `BrowserTips.seen(_:)`, from `statusUpdates`: `status` says pending just after launch
even for a seen tip). Release builds show at most one a day; debug builds have no wait. Settings › General ›
**Show Tips Again** (#368) sets `BrowserTips.showAgainKey`, which has the next launch reset TipKit's record, as that only works before
`Tips.configure`; the button is dimmed until then, and it doesn't touch the welcome),
`DroppedMediaSheet` (#107: "QueueSync Doesn't Import Files", shown when files are dropped anywhere in `RootView`'s window, which accepts them with `.dropDestination(for: URL.self)` once the first-launch notice is acknowledged and presents the sheet from its own `Color.clear` background view; one row per `DropDestination` with an Open button for Music, Books or Photos via `NSWorkspace`; the line above them is left out when only videos or other files were dropped, #276; nothing is imported),
`FirmwareUpdateSection` (the release notes are in a `DisclosureGroup` that starts closed, with no scroll view of their own, #99; open, they're cut to `releaseNotesLineLimit` lines with Show More / Show Less, shown only when a hidden full-height copy is taller than the cut text, #255),
`LibraryCategoryView` + `GroupTableView` +
`TrackTableView` (library browser with "can sync" and "On Q2 / next sync"
marks, compared with `DeviceMonitor.comparedDevice` (#81: the connected player, else the one picked under Players or unplugged last, else the one read most recently; a connected player with no record shows no marks, never another's); the
two lists are AppKit `NSTableView`s with plain reused cells, built by
`AppKitTableSupport` (whose `OnPlayerColumn` heads every browser's On Player column with a headphones icon (`symbol`, #243; chosen from a throwaway app's screenshots over the player's own icon and drive icons), put in the header's title as a text attachment, since a header cell's `image` isn't drawn, with "On Player" as its accessibility label; one fixed width whatever the player is called, so the lists keep one width (#231), at least `minimumWidth` (40: narrower, the sort arrow beside the icon doesn't show), with the compared player's own title, "On Sam's iPod" (#81), as the header's tooltip; `setTitle` also unhides the column, which can't be hidden (#243: not in `TrackTableView`'s header menu, `canHide: false` in `MediaTableView`'s); `OnPlayerColumn.shows` compares that tooltip and checks for the icon, so a table only retitles and redraws when the compared player changes), because SwiftUI `Table` hosted a view per cell and
removing thousands of them hung the app. The main window's minimum width in
`QueueSyncApp` must fit the widest sidebar and Song Info plus the two lists at
their narrowest, or the content doesn't fit and is clipped (the songs pane's
narrowest is 220; narrower than its columns, the inset table draws square
rows and scrolls sideways, #106, #234; it refits its columns when the "On …"
column is retitled); in Playlists the number column is titled **Order** and shows each song's place in the playlist instead of its track number (#227): `LibrarySnapshot.placedSongs(_:in:)` (`Core/Models/PlaylistOrder.swift`) pairs the songs listed with their places in the whole group, repeats getting each of theirs and searched songs keeping their real ones, and `TrackTableView`'s `places` takes them, its `showOrder` retitling and sizing the column; places follow `playlist.trackIDs`, the order `PlaylistWriter` writes; the toolbar's search field narrows both lists with `LibrarySearch`,
and the view clears the song selection when a search changes the songs listed,
because `TrackTableView` drops it without reporting it; Artists, Albums and Genres start with All Songs, `LibrarySnapshot.allSongsGroup`, added by the view and kept out of `artistGroups` and the others, which look up ticked rows; the three share one song table, whose `listID` clears the selection and scrolls up when the category changes, since a new table for each took about half of every switch (#406)), `ConnectPlayerView` (the sidebar's
"Connect Your Player" page while no card is connected; selected on
first launch: its title, the line under it and the sidebar row come from
`DeviceMonitor.connectPageWording` (`Core/Players/ConnectPageWording.swift`),
which follows the player models set up (`DeviceMonitor.setUpPlayers`): one
names it, two name both, three or more give a count; the "Your player:"
choice only picks the connect steps shown, is saved as
`DeviceMonitor.chosenPlayerID`, and changes to each connecting card's
player), `PlayerChooserField` / `PlayerChooserSheet` (`Views/PlayerChooserSheet.swift`,
#151: every player choice is one button that shows it, like a pop-up
menu, the chosen player or "Choose a Player", and opens a sheet with a search field and sections from
`PlayerCatalog.chooserSections` in `Core/Players/PlayerChooserList.swift`:
Recognized Now (the setup window passes `recognized:
connection.matchedPlayers`, the one or several players whose USB
signature the drive matches; each is left out of the later sections, and
one the chooser doesn't list, retired and not set up, is dropped), then
Your Players (left out with `yoursFirst: false`, the wizard's Start From,
where owning a player doesn't make it a better copy), then makers
alphabetically, Custom Players, then the `isFallback` players under Other.
Recognized Now and Your Players are parts (`isPart`), and the first
section after them has `startsCatalog` set. The table gives each part,
and the catalog ("Add a New Player", `PlayerChooserSection.catalogHeading`,
before that section's bar), a large unshaded heading row with space
above it; makers, Custom Players and Other keep the grey bars. A part's
heading is not a group row, so it can't be selected and scrolls away
(#199). All of it is
shown by `PlayerChooserTable`, an `NSTableView` like the browsers' with a
shaded, pinned group row per section (SwiftUI's `List` can't shade or pin
its headers); which players appear follows
`splitForMenu`; search matches full name, short name, maker and
`identity.aliases` with case, spaces and punctuation ignored; an optional
button at the bottom left (also in the middle of an empty search) runs its action after the sheet closes, so another
sheet can open), `NewDeviceSheet` (asks which player a new drive belongs to with the chooser,
preselected from a USB signature match or, only while no player is connected
and no card is set up for it yet, the chosen player
(`PlayerCatalog.preselection(chosen:setUp:playerConnected:)`, #411;
otherwise "Choose a Player"); the chooser's link,
**Set Up a Custom Player…** (bottom left, and in the middle of an empty search), opens `CustomPlayerWizard` and selects the
saved player; then, for every built-in player, which firmware, ending with
"Other or modified firmware…", which opens the wizard as
`CustomPlayerWizard(otherFirmwareOf:)` and selects the saved player, or
restores the previous firmware on Cancel; custom players skip the firmware
step; for a player with more than one drive, which drive: a line when
`DeviceMonitor.driveChoices` is sure, else a "Which drive is this?"
pop-up, or one ticked row per drive when its new siblings came too, each
confirmed with its own Open panel; a drive whose sibling is already set up
gets the player and firmware from it and is asked only which drive),
`AutoSyncAnswersSheet` (the **Advanced…** sheet next to a player's Auto-Sync
picker, enabled with Sync Automatically: one picker per `AutoSyncAnswers`
question, saved on Done through `DeviceMonitor.setAutoSyncAnswers`, player-wide;
the section footer is `AutoSyncAnswers.footer` ("never eject" only while
When a sync finishes is Leave It Connected) plus `AutoSyncAnswers.summary`
when an answer isn't the default, #99, #105),
`OpenAtLoginPrompt` (one line under a Q2's Auto-Sync picker while auto-sync
is on and the app doesn't open at login; `LoginItem` wraps `SMAppService`
for it and `AppSettingsView`'s toggle, the real control),
`SongInspectorView` (the
browser's song inspector, opened or closed by double-clicking a song, View ›
Show Song Info (⌘I; `SongInfoCommands`, enabled by the `offersSongInfo`
focused value) or the toolbar button, opened by Show Info, and never closed
automatically; the square picture is `InspectorArtworkView`, shared with
Book Info (the picture in `Audiobook.artworkFileURL`, read by
`EmbeddedArtwork`) and Episode Info (the show's `artworkURL`); artwork via
`LibraryModel.artworkData(for:)`, one whole-library `LibraryArtworkReader`
opened on first use), `HelpView` (the Help › QueueSync Help window,
`HelpCommand`; draws `UserGuide` from the copies of the guide and its player
pages in the app's resources, each added to the target in the project file;
the sidebar lists the chapters, then the player pages under "Players"; the Dock icon stays while
it's open), `LibraryStatusView` (its playlist count leaves out playlist folders, as
`SelectionResolver` does, #105; also `AudiobookStatusView`,
`PodcastStatusView`, `PhotoStatusView`, and `DeviceSourcesStatusView`, the footer on a Q2's General tab:
one clickable line per source the Q2 syncs, named as in the capacity bar
(Music, Audiobooks, Podcasts, Photos, #111), from `LibraryModel`,
`AudiobookLibraryModel`/`PodcastLibraryModel`/`PhotoLibraryModel` `isReading`, `health` and `readDuration` (`nil` after a sync's read, which isn't timed). Every box says Reading while `isReading`, also over a list that's read again, and the Refresh button dims (#317);
`RootView` picks the footer from the sidebar selection and puts it below the list, not in a bottom inset, where rows showed through it, #260; all five sit in `SidebarStatusBox`, which
adds the header saying the numbers are the Mac's, "<Kind> on This Mac" or "On This Mac" on a
Q2's General tab, never what's on the player, #246, and their health line is a plain "OK to sync", #277.
On a player's other tabs `RootView` shows that kind's own box, from `DeviceTab.libraryKind(for:)`, #305.
A library that can't be read gets a few words from `LibraryReadProblem`, the full message in the hover tip, #296),
`MenuBarContent`,
`AppSettingsView` (three toolbar tabs, #122: **General** for login, the version check, the player list update, audiobook tags (#147) and Messages; **Players** for Your Players and Custom Players; **Scripts** for when each of the user's scripts runs, #174; turning one on from Off warns first. Each tab is its own fixed-size grouped `Form`, so the window fits its tab. Footers are one line at most, with detail in help tags (#241): the version check has none, the player list shows only which list is in use, Messages and Your Players have none; only Scripts keeps its warning both as the footer and in the turn-on dialog, since scripts can change or delete files. New settings go in the tab they belong to, or a new tab; no tab gets an open-ended stack of sections. Player › New Custom Player… and Edit Players… set `AppNavigation.playersTabRequested` to show Players. Your Players, Custom Players and Scripts are each a bordered `ScrollView` of rows, four rows high, since a `List` nested in the grouped `Form` didn't scroll and cut off a fifth row (#201, #210), with `.scrollIndicators(.visible)` so a longer list shows its scroll bar (#208); Scripts' `scriptRow` has no selection, just its timing menu: Your Players' `cardRow` (click to select) and Custom Players' `customPlayerRow` (`selectPlayer`: click selects one, ⌘-click adds or removes, Shift-click selects a range from `selectionAnchor`; double-click edits). Both have their buttons under them for the selected row, like
System Settings' Login Items, so the window stays one size; Custom Players for custom players, and Your Players:
every saved card from `DeviceMonitor.rememberedCards`, a player's drives in one
`RememberedCard` row from `[KnownDevice].rememberedCards(in:)`, its gray line ending in `DeviceMonitor.state(of:)` (#409), with Rename… (an alert with a text field, then `DeviceMonitor.setName(_:uuid:)`, which the General tab's `PlayerNameSection` also uses) and Forget… for
the selected one (Forget… greyed out only while `DeviceMonitor.isEjecting`). For a connected one, `ejectThenForget` (#251) first checks what `AutoSyncController.eject()` waits for (`isCardInUse()`, `ejectCountdown`, `isEjectingWhenDone`), as a sync can start from the menu bar while the dialog is open (#202), then calls `DeviceMonitor.eject()` directly, as the sheets' own Eject buttons do, so no "ejected" notification is posted; a failed eject changes nothing, and its `errorMessage` moves to the line under the list instead of the main window's alert. Then, as for one not connected, it calls `DeviceMonitor.forget(_:)` →
`DeviceStore.forget(uuids:)` and drops each drive's contents record, #63;
both Forgets (this and the page's `forgetConnectedDevice()`) forget all of a player's drives, then pass `chosenPlayerID` through
`[KnownDevice].chosenPlayer(_:afterForgetting:)`, which clears it when the
forgotten card was its player's last),
`CustomPlayerWizard` (see "Custom players").

Shared parts of the Q2's page and its sheets:

- `SyncSectionHeader` (`SyncSectionHeader.swift`): the top of every content
  tab, like Finder's iPod page: the "Sync … onto [Q2]" checkbox, the
  right-aligned "Sync:" choices (`SyncChoiceOption`) and an optional
  `SyncSectionNote`. A note with a button to fix it is a `SyncSectionButtonNote`,
  which puts the button right after the text: **Allow Access…** on the Music tab
  (#284) and **Change…** on the Photos tab. All four tabs show the same orange one when the next sync
  removes everything of a type that's on: nothing chosen can be copied, and no
  chosen item that can't be has a copy on the card, which would stay
  (`PlayerWording.nothingToSyncNote`, #311, #330). `NothingToSync.check` (Core) is
  the one rule; each selection's `nothingToSync` feeds it from the library, the
  player's formats and the manifest, as the planners do (`NothingToSyncTests`
  compares them). It also needs a healthy library, since a
  sync otherwise stops (Music, #309) or leaves the card alone (the others).
  With audiobooks on, there's no note, and the capacity bar counts the card's books
  as staying, with `AudiobookLibraryModel.isListMissing` (#324).
- `SyncMessagePage` and `SyncMessageButtons` (same file, #310): what a tab
  shows when a message takes the list's place (no access, couldn't be read,
  empty). There's no header, so no checkbox; the page puts the orange note above
  the message, and the buttons get "Turn Off <Kind>" below them while the kind
  is on (`DeviceSyncSettings.turnOff`, an edit until Apply). All four show
  their "off" note on every such page, as a sync then removes the files without
  reading the library (#312). An empty Photos library with photos on has no note either (#324).
  The sidebar's browsers show the same Music pages (`LibraryNotReadView`,
  without `devices`) with no Turn Off button.
- `ContentSyncChoice.canChooseItems` is every tab's list's `isEnabled`: the kind
  is on, and its choices matter (not under "All"). `.disabled` around a
  `ChecklistTableView` stops the mouse, but doesn't dim the AppKit table or stop
  a press through accessibility (#319). The bar's counts stay with the kind off:
  `AudiobookSelection.checkedBooks(in:)` and `PodcastSelection.checkedIDs(in:)`
  count for Books and Episodes, and `PodcastSelection.ruleCheckedIDs(in:)` keeps
  the rule's gray ticks in the Episodes list (#357). The Episodes list's ticks are
  `checkedIDs(in:)` too, so they always add up to the count (#372). Syncs use none of them.
- With a kind off, `DeviceView` gives the capacity bar an empty library, so the
  card's files count as Not selected without reading it (#312, photos #354).
- `LibraryListState` (Core) is the `state` of the audiobook, podcast and photo
  models. A re-read that fails keeps the old list; why it failed is in the model's
  `readError`, which the sidebar's box shows, as for Music (#317).
- The sidebar's Books and Episodes pages read only while no list is `.loaded`, like
  Photo Albums (#407). Refresh, a sync and the player's page (`DeviceView` and its
  tabs) read again. Leaving a page cancels its `.task`, but not the read: AVFoundation's
  `load` ignores cancellation (macOS 27.2), so the list kept is whole. The
  `leftPage` tests in `AudiobookTests` and `PodcastTests` fail if that changes.
- On the Music tab, `SyncSelection.albumsByArtist(in:)` gives the albums a ticked
  artist brings whole: ticked and dimmed in Albums, counted on the bar, left alone
  by a ⌘-click, like books chosen through their author (#317).
  `PlayerWording.songsNotPlaylistNote` is the line on Playlists for a profile
  without a playlists block (#306).
- `FilterTextField`: the small filter field above a tab's list; it registers
  with `AppNavigation` so Edit › Find (⌘F) reaches it.
- `DeviceSyncBar`: the bar under every tab: the capacity bar and Revert,
  Apply, Sync and Stop. Sync and Apply are SwiftUI `Menu(primaryAction:)`
  buttons (#247): the click syncs, the arrow's menu picks Review & Sync or
  Sync Now (`@AppStorage(SyncReviewSetting.key)`, one for every player, Review
  & Sync to start) and goes ahead with it (#412), and the title gets "…" with
  Review & Sync. The two items are `Toggle`s: they show the checkmark, and
  unlike a `Picker` also report a click on the checked one. `.id` on the
  choice rebuilds the menu, as macOS 27 builds it once and kept its first
  checkmark (throwaway test app). It stays grey: in a throwaway test app no
  SwiftUI way made this button blue, and an AppKit `NSSegmentedControl` that
  could be blue blended into the capacity bar.
- `SyncReviewSetting` (App): the remembered choice, its two titles, the
  menus' title (`menuItemTitle`, "Review & Sync…" or "Sync Now", used by
  the Player menu, the sidebar row's menu, the Dock menu and the menu bar
  item) and `howToReview`. All four are enabled by
  `AutoSyncController.canSyncFromMenu`: `canStartCardOperation`, and no
  unapplied changes on the player's page, which the sync would leave out
  (#338). Automatic syncs and a notification's Sync Now don't ask it.
- `CardToolsSheets.swift`: `VerifyCardSheet` (check the card's files and
  make damaged ones again); state in `CardVerifyModel`.
- `PodDataSection.swift`: `PodDataSection` + `RestorePodDataSheet` (back up
  and restore Q2 Pod's data, the `podDataBackup` extension) and `PodDataText`
  (the words the menus and the backup folder panel use); state in
  `PodDataModel`.
- `KindNeedsFirmwareView`: a tab's content when the card's firmware lacks
  the kind and another firmware has it ("Audiobook Sync Needs Q2 Pod").
  With `leftover`, it also says what that firmware left on the drive and
  offers Show in Finder (#46).
- **Checkboxes** (app, User Guide, player pages): "check" and "uncheck",
  never "tick". Where "check" could be read as "verify", say "choose" or
  "select" ("Choose what you want", not "Check what you want"). Code and
  comments may still say `ticked`.
- `PlayerWording` (Core › Device): "your player", "On Player" and the "On …"
  column's ID and title. The browsers, `TrackTableView` and `GroupTableView`
  take the compared card's short name (`player:`) for the column header and
  tips; `TableIcon.song`, `.item` and `.groupOnPlayer` take it too.
  `groupTip` words a group's icon tip from its `GroupMarks`: how many can't be
  synced (#371), and for a playlist on a player that gets no playlists, that
  it gets the songs (`GroupRow.songsOnlyNote`, #355). `TableIcon.song` puts `Track.unavailableReason`
  in its sentence with `String.midSentence`, which keeps names' capitals (#360).
  `PlayerWording.drive` / `driveTitle` name the drive synced to: "card", or
  "built-in memory" on a Built-in drive (`DeviceProfile.driveRole`).
  `yourDrive` says it as the user's own for setup and the Allow Access
  panel: "your Q2's card", or "your iPod" when the drive's own word names
  the whole player (#223). The sync sheet, the capacity bar and the card-only labels (`CardOnlyAction`,
  `CardOnlyGroup.summary`, which take the word) use them. The sync engine's
  messages take the word too (#66): `VerifyResult.changedLine(on:)`,
  `SyncReport.unfixedLine(of:unfixable:recheck:drive:)`, `SyncPlan.summary(applyRemovals:on:)`,
  `SyncSafety.assess(on:)` and `AutoSyncPolicy.decide(on:)`; the planner,
  `PathGuard` and `SyncManifest.load` read it from the profile, and
  `PathGuard.Violation` and `ManifestError` carry it. `WordingTests` fails
  on a plain "card" in those files.
- `FirmwareInstallSheet` and `FirmwareFinishedSheet`: the Install Firmware
  sheet, opened from the General tab and the Player menu
  (`FirmwareInstaller.isPresentingSheet`). `FirmwareInstallSheet.pickStockFile(_:)`
  is the Open panel for the maker's file. Where the stock file can be
  downloaded (`FirmwareWording.stockDownload`), the stock-first step's
  default button and the stock tab offer `downloadStockButton`. A firmware
  file can also be dropped on the sheet; only the hover tip of **Choose
  File…** says so (`FirmwareWording.chooseFileTip`, #276). The page after a
  failed install has no download button, so `manualLine` doesn't name it there
  (#374). `FirmwareWording.sizeText(_:)` writes every size on these screens (#375).
- `keepsSheetCentered()` (`SheetCentering.swift`): re-centres a sheet in its
  window when SwiftUI changes its size after it opens.
- `readsSheetSpace(_:)` (`SheetCentering.swift`): reports the tallest a
  sheet may be, its parent window less the toolbar and 8 pt, again on every
  resize. macOS lets a sheet grow to the screen's height, past its window
  (checked in a throwaway test app: a sheet hangs from under the 52 pt
  toolbar). A sheet opened while QueueSync is in the background gets its
  parent only as it begins, so the reader waits for
  `willBeginSheetNotification` when there's none yet. Ready to Sync uses it,
  less the drive's name `SyncSheet` shows above it (`heightAbove`).
- `allowsQuitting()` (`SheetQuitting.swift`): lets Quit reach `AppDelegate`
  while the sheet is open; macOS ignores Quit by default (#222). On the sync,
  firmware, Verify and restore sheets. Sheets you fill in keep the default.

---

## 4. Players and profiles (and adding a player)

Every fact about a player lives in its **player definition**
(`QueueSync/Core/Players`): `PlayerDefinition` holds the identity, USB
signatures and connect steps, storage facts (file systems, mount path,
state folder, whether USB hides the partition table), shared base features
and one `FirmwareDefinition` per firmware (feature blocks that patch the
base, instructions, reserved items, extensions). Built-in players are the
entries of the bundled `BuiltInPlayers.json`, generated from
`PlayerDefinitions/` (#168, below); custom players use the same type (see
"Custom players" below). The catalog file has a top-level `catalogVersion`
(`BuiltInPlayerCatalog.Contents`; `BuiltInPlayers.bundled` holds it) that
only goes up, for the fetchable catalog (#50, docs/PLAYERS.md §16): bump it
in `PlayerDefinitions/catalog.json` whenever the catalog is published. A built-in entry can set
`minimumAppVersion` (the oldest QueueSync that can use it) and `retired`
(left out of the "Your player:" menus by `PlayerCatalog.splitForMenu`
unless a card is set up with it; it still resolves, so set-up cards keep
working; `players(matching:)` ranks it after every current player, the
catch-all included, so it's recognised only when nothing current matches;
and `preselection(matched:setUp:)` keeps the setup window from starting on
it for a new drive unless a card is set up with it). Both are written only when set; the checker refuses a malformed
version and either field on a custom player. Never delete a player or
firmware, or change an ID: retire it.

**The players in use** (#50 step 2, docs/PLAYERS.md §16.4).
`BuiltInPlayers.all` is the bundled list (the compatibility table, Help pages,
ID look-ups and tests). The app reads `ActivePlayerCatalog.shared`
instead: `PlayerCatalog.withCustom` (its `builtIn:` parameter defaults to
it), `InstallableFirmware` and `FirmwareWording`. It starts as the bundled
catalog; `apply(downloaded:)` runs `CatalogSelection.choose` (pure: a
download counts only with a readable `schemaVersion` (up to
`BuiltInPlayerCatalog.currentSchemaVersion`, 2) and a higher
`catalogVersion`; each entry is used if built-in, new enough for the app
and passing the checker, else the bundled entry with its ID; an entry the
download couldn't decode (`Contents.unreadable`, kept in its place by
`position`) falls back the same way, by its `id` if readable; firmwares
keep only the bundled firmware's extensions; bundled-only players follow
the download's) and keeps the result behind a `Mutex`. Nothing applies a
download yet (step 4). The caller verifies first:
`CatalogSignature.verify(catalog:signature:)` checks the `.sig` (base64
Ed25519 over the file's exact bytes, CryptoKit) against
`CatalogSignature.publicKeys`, two slots (current, next) so the key can
change without a gap. The first slot holds the key the maintainer made with
`swift Scripts/catalog-key.swift new` (private key in the maintainer's login Keychain,
backed up in 1Password); with no key, nothing verifies, so no download is
used.

**Downloading it** (step 4, CATALOG_UPDATE: Debug, Release and
`swift test`). `CatalogDownloader` (Core) fetches
`https://queuesync.emediadesigns.com/players/v1/catalog.json` with the saved
ETag (`If-None-Match`, only while a verified copy is saved; a 304 changes
nothing), then its `.sig`; verifies, decodes entry by entry
(`BuiltInPlayerCatalog.decodeDownload`, schema 2: one entry this app
can't read no longer makes the whole download unreadable; `decode`, for
the bundled file, stays strict) and checks the download is
usable (`CatalogSelection` verdict `.downloadUsed`); only then writes both
files to `Application Support/QueueSync/Catalog/` with `Catalog State.json`
(ETag, last checked, last updated). Every failure keeps the last good copy
and returns a `Failure` for the log; with no public key it makes no request.
`cached()` re-verifies the saved copy. `CatalogUpdateModel` (App, owned by
`AutoSyncController`) applies the cached copy before `devices.start()`,
then wakes hourly and checks when the last check is a day old (if
"updatePlayerListAutomatically" is on), applying through
`ActivePlayerCatalog.shared.apply(downloaded:)` and
`DeviceMonitor.refreshCatalog()`. App Settings has the toggle and a line
saying which list is in use. After `.updated`, `announce` compares the players in use before
and after (`PlayerListNews`, Core, #384: added players, and audiobooks, podcasts or photos one of
the user's cards can now hold and hasn't turned on) and posts `NotificationManager.postPlayersAdded`
and `postPlayersGained`, each with its own ID so a list can show both, unless it's the first list,
`newestPlayerListVersion` says it was seen, or `canShowAlerts()` is `false`; it never asks for
permission. Tests: `CatalogDownloadTests` (a stub loader), `PlayerListNewsTests`. `PlayerCatalog` finds a definition by ID;
`PlayerDefinition.profile(firmware:drive:)` resolves the `DeviceProfile` the app
reads. A saved card names its `playerID` and `firmwareID`;
`ConnectedDevice.profile` is resolved once, on connect. A card whose player
isn't in the catalog isn't connected (the user is told once).

**Players with more than one drive** (docs/PLAYERS.md §7.1, #19; step 1,
the data, is built). `storage.drives` lists a player's drives
(`DriveDefinition` in `PlayerDrives.swift`): an ID, a role (`builtIn`,
`card` or `disk`, a struct so a newer role still loads; `disk` is a player's
only drive, the iPod's), the name shown, an optional `word` / `titleWord`
the app's text calls it (`DriveDefinition.effectiveWord`, else the role's
word; the profile's `driveWord` / `driveTitleWord`, read by
`PlayerWording.drive` / `driveTitle` / `isCard`, #64; `CardConnection.worded(for:)`
words a disk that came in as `.otherDrive` as a plain connection), optional
storage facts that replace the player's (mount path, file systems,
partition scheme, free space to keep), optional `holds` (content kinds;
recorded and checked, not yet used) and optional `recognition` hints
(volume names, disk models, a size range; for setup, not yet used). An
empty list means one Card drive with the player's facts
(`StorageFacts.effectiveDrives`), and it isn't written, so the Q2's, the
R1's and custom players' JSON is unchanged. `StorageFacts.drive(_:)` finds
a drive, falling back to the Card drive (or the first) for `nil` or an ID
the player doesn't have; `facts(for:)` merges a drive's facts over the
player's. The profile carries `driveID` and `driveName`, takes the drive's
storage facts, and puts the drive's own mount path into an
`.absoluteDevicePath` playlist style. A saved card's optional `driveID`
picks its drive (`KnownDevice.profile(in:)`); `DeviceStore.rememberAccess`
saves it for a new card and keeps a known card's unless one is given
(the setup sheet passes it). Step 2a's groundwork, in
`Core/Device/DriveMatcher.swift`: **`DriveSiblings`** tells that two
mounted drives hang off the same USB device (the same
`DriveIdentity.usbLocationID` and, when both report one, the same
`usbSerialNumber`; a drive without a location ID has no siblings), and
**`DriveMatcher.choose(for:_:)`** returns a `DriveChoice`, `.sure(drive,
because:)` or `.ask(suggested:)`: a player with one drive gets it; in a
card reader (`.otherDrive`) a player with USB signatures gets its Card
drive (a custom player has none, and by cable it also looks like a card
reader, so the rule is skipped); a drive already set up from a sibling
leaves the other; then the recognition hints (`hintsFit`: all given hints
fit, one fails, or none can be checked) pick the one drive that fits, or
the one drive not ruled out; otherwise it asks, suggesting the Card.
`DeviceMonitor` keeps each mounted volume's identity
(`siblingUUIDs(of:)`) and builds the matcher's input in
`driveChoice(for:player:)` (size: the whole disk's, else the volume's);
`confirm(_:player:firmware:drive:leavingOut:)` saves the drive and returns
whether access was granted. Step 2b, the setup: **`DriveMatcher.chooseTogether`**
matches sibling volumes set up in one sheet (a drive one is sure of is
taken for the others; two sure of the same drive are both asked), used by
`DeviceMonitor.driveChoices(for:player:)`. **`DriveSetUpGroup.make`** gives
a new drive's siblings not set up yet (`DeviceMonitor.pendingSiblings`,
kept out of `postponedVolumes`) and a sibling already set up for a player
with more than one drive (`pendingSetUpSibling`). Such a later drive asks
even while a card is connected (other new drives wait until none is), and
`RootView` holds the sheet until nothing is using the card. After the
first drive is granted, `refresh` makes the second the pending drive, so
a cancelled second panel brings the sheet back for it; drives unticked
are postponed then (`leavingOut`). Later and Ignore take the siblings too
when the sheet showed them. The checker requires unique, non-empty drive IDs, a
name, a known role, at most one drive per role, a mount path starting with
`/` and, with more than one drive and absolute playlist paths, a mount
path on every drive, `holds` naming only kinds some firmware has, and a
sensible size range. `PlayerCatalog.anyPlayerReads` takes the file systems
of every drive.

**Limits are data too** ("Device limits in the profile", #5). Storage
facts carry the partition scheme the player needs, `keepsFirmwarePartition`
(never suggest erasing the disk; saved only when `true`), `nameRules` (longest
name in UTF-8 bytes; case sensitivity, which the checker refuses until a
player needs it), `reservedFreeBytes` and `cardOnlyMusicScope` (the music
folder only, the cautious default, or the whole card). Feature blocks
carry their own limits: `albumCovers` (file name, largest size, the names
the player reads as folder art), `audiobooks` (file size that won't play,
length that may not), `podcasts` (`allowsVideo`, recorded for when video
syncs) and `photos` (screen and output size, photos per grid, albums).
`DeviceProfile` exposes the blocks (`profile.photos?.maximumPerAlbum`) and
the storage values, and the engine takes them as parameters: `CardLayout`
and the planners pass `nameRules.maximumBytes` to `FilenameSanitizer`
(which has no limit of its own), `SyncPlanner` and `FolderCovers` take the
`AlbumCoverFeature` (`nil` plans none and removes QueueSync's old ones),
`PhotoPlanner.plan` takes the `PhotoFeature`, `SyncSafety` and
`CapacityEstimate` take the reserve, and the sidebar browsers judge by
`DeviceMonitor.referenceProfile`. `ReservedItemRules.common` (Windows'
`System Volume Information` and `$RECYCLE.BIN`) is added to every
firmware's list. Why the Q2's numbers are what they are is noted in
`docs/research/SHANLING_Q2.md`, not in the engine. Codable defaults for a
definition that leaves a fact out are the cautious ones (100 bytes, 200 MB,
music folder only, no scheme); a `photos` block must give a screen size,
and its output size defaults to twice that.

**Features follow capabilities, not firmware checks** (#6). Every
feature is an optional block: `profile.playlists` (with `loading`:
`.imported`, which the user does on the player, or `.direct`, the default),
`albumCovers`, `audiobooks`, `podcasts`, `photos`. No block means no tab
contents, no settings, no planning and no folder rights: `PlaylistWriter`
plans nothing without `playlists` (old playlist files stay on the card and
in the manifest), `PathGuard`'s managed areas are music, state and the
playlist folder if any (with playlists at the top of the card, #163, only
playlist files directly at the root, never a folder or hidden item; the
`._` sweep there takes only playlist companions and those of QueueSync's own
folders; with playlists inside the
music folder, #180, `profile.playlistsInMusicFolder`, the music folder's
rules apply, `CardScanner.playlistFolderFiles` gives only the files directly
in it, and `CardOnlyFinder` doesn't skip it), and its content-folder exceptions come from
`ContentKind.folderRule`. "Only changed playlists", "Put All Up for
Import", the import counts and the import step apply only when
`importsPlaylists` (`PlaylistPlan.applyImportSettings`). `CardOnlyFinder`
also skips the folders of supported non-music kinds. The device page's tab
bar is `DeviceTab.tabs(for:)`: the profile's `kindsOnAnyFirmware`, so a
kind only another firmware of the player has (stock's Audiobooks, say)
keeps its tab, which says what's needed. Code-only behaviour asks for its
extension: `firmwareInstall` (the Firmware Updates section, Player ›
Install Firmware… and Check for Firmware Updates, `checkFirmwareUpdateFile`),
`firmwareUpdateCheck` (update status, notifications, the installed version
kept after an install), `podDataBackup` (the Pod Data section and menu
items, `checkPodDataPath`; asked of `extensionsOnAnyFirmware`, so a backup
can be restored on either firmware) and `coverFlowRefresh` (the Covers
note from `Core/Players/CoverFlowRefresh.swift`; otherwise the firmware's
`Instructions.coversNote`, or a general line). Player menu items are hidden
only when a connected card's player lacks the extension. The
firmware install and update-check code works on `InstallableFirmware`
(a built-in firmware with `firmwareInstall` and a `firmwareSource`;
`InstallableFirmware(profile:)` is `nil` for any other), for whichever
player is connected. A test
(`NoFirmwareChecksTests`) fails if `.q2Pod`, `.q2Stock`, `.shanlingQ2`
or `firmwareID ==` appears in code outside `Core/Players`,
the `Firmware*` files and `DeviceStore.swift`.

**Wording** ([`docs/PLAYERS.md`](PLAYERS.md) §11, #7). App text that names
the player takes it from the profile: `playerShortName` ("Eject, then
unplug the Q2", "On Q2", "Show Q2 Music") and `firmwareName` ("Q2 Pod 1.9
is available"). With no player known, `PlayerWording` says "your player",
"On Player" and "Show Player". Steps on the player (library scan, playlist
import, covers) stay in the definition. A tab whose kind only another
firmware holds shows `KindNeedsFirmwareView`: its title lists the firmwares
that hold it (`DeviceProfile.firmwaresHoldingKind`, "Audiobook Sync Needs
Q2 Pod"), its text is the firmware's `instructions.missingKindReasons[kind]`
(for audiobooks and podcasts, what the maker does or doesn't mention, the
rule since #183) or a general sentence. Below, `DeviceProfile.firmwaresToGet(for:)`
gives each such firmware that has a `howToGetURL` and that QueueSync can't
install on that player (#394: Sonix on the R3 Pro II, Rockbox on the H2; in
builds that can't install firmware, every one with a page), as a `FirmwareToGet`:
the "How to Get Sonix" link and, under it, the line saying to choose it under
**Firmware** on the **General** tab afterwards. What another firmware left of the kind on
the drive (#46) comes from `LeftoverContentFinder` (Core › Device):
`find(profile:manifest:listFolder:)` takes each kind the profile has no folder
for, looks for the folder of each other firmware that holds it
(`DeviceProfile.kindFoldersOnOtherFirmwares`, from the definitions, so "from
Sonix … in the Podcast folder" on the R1 and R3 Pro II), and adds up the `cardSize` of the
manifest's records for that kind whose files are still there
(`listFiles(in:cardRoot:)`: relative paths, hidden files skipped). Files
QueueSync didn't copy never count. `DeviceMonitor.cardLeftovers` holds the
result, worked out in the background manifest read and again after a
firmware switch; only the player's tabs say so (`tabMessage`), not Ready to
Sync (#236). Nothing is ever
deleted, so `PathGuard` is unchanged. Both fields are optional; the checker
refuses a reason for a kind the firmware holds and a link that isn't https.
Extension text stays with its extension: the Pod data backup's words are in
`Views/PodDataSection.swift` (`PodDataText` for the menus, busy reason and
folder panel). `WordingTests` fails if "Q2", "q2" or "Shanling" appears in
code (comments left out) outside `Core/Players`, the `PodData*` files and
`DeviceStore.swift` (which holds `KnownDevice.legacyFirmware(kind:)`, how
records saved before players are read), with no exceptions. The firmware
screens build their sentences with `FirmwareWording` (player, maker, file
name, menu path and firmware names from the definition; the battery level
and recovery line from `firmwareUpdateBattery` and `firmwareRecovery`, and
the stock link's words from `downloadPageName`, so the R1's community copy
of stock reads "Open the Community Copy" instead of "Open HiBy's Download
Page", and a stock file with a download `url` gets "Download HiBy's Firmware"
and its size); saved IDs
are player-neutral too (the browsers' "On …" column is
`PlayerWording.onPlayerColumnID`, `"onPlayer"`; the connected
notification's category is `PLAYER_CONNECTED`). Tests check that
the sample players' words never say Q2, and that the permission prompts
in `project.xcproj` (`…UsageDescription`, shown by macOS for every
player) say "your music player". `NSRemovableVolumesUsageDescription` is
there for songs on an external drive (#361) and for the user's scripts
(#174): scripts run outside the sandbox, so the card access QueueSync was
given doesn't cover them, and macOS asks in QueueSync's name. For scripts it
asks once per build with local signing; for songs on a USB drive it didn't
ask in the test on 2026-12-27.

The Q2's values:

| Field | Q2 Pod | Stock |
| --- | --- | --- |
| `musicFolderName` | `Music` | `Music` |
| `appStateFolderName` | `.queuesync` | `.queuesync` |
| `playlists` | `_explaylist_data`; `.m3u`, UTF-8, CRLF, `#EXTM3U`/`#EXTINF`, `/mnt/mmc/…` paths (confirmed on Q2 Pod 1.8.9); 100 playlists, 63-byte names; imported | same (format **unverified**) |
| `reservedItems` | shared list (below) | shared list |
| `libraryScanStep` / `playlistImportStep` | Library → Update Library → Scan music now; Library → Playlists → Import | Local Songs → Update Library → Scan music now; Playlists → Import |
| `coverRefreshSteps` | System settings → Display → Coverflow → Refresh Coverflow, then open Cover Flow | none (**unverified**) |
| `versionLocationHint`, `deviceMountPoint` | About › "CFW. Version"; `/mnt/mmc` | About; `/mnt/mmc` |
| `coversNote` | (Cover Flow text from the `coverFlowRefresh` extension) | Now Playing and Album Wall after a library update |
| `extensions` | `firmwareInstall`, `firmwareUpdateCheck`, `podDataBackup`, `coverFlowRefresh` | `firmwareInstall` |
| `partitionScheme`, `fileSystems` | Master Boot Record; exFAT, FAT32 | same |
| `nameRules`, `reservedFreeBytes`, `cardOnlyMusicScope` | 100 bytes, not case-sensitive; 200 MB; whole card | same |
| `albumCovers` | `cover.jpg`, 1000 px; reads `cover`/`folder` `.jpg`/`.jpeg`/`.png`/`.webp` | same |
| `audiobooks` | `Audiobooks` (#48); 2 GB (2³¹ bytes) won't play; over 24 h may not | `nil` (tab says it needs Q2 Pod) |
| `podcasts` | `Podcasts` (#20); audio only | `nil` (tab says it needs Q2 Pod) |
| `photos` | `Photos` (#68); screen 375 × 290, output 750 × 580; 500 per grid, 200 albums | `nil` (tab says it needs Q2 Pod) |

**Reserved items** (`ReservedItemRules`, case-insensitive):

- every hidden (`.`-prefixed) item at any depth, except the app's own `.queuesync`
  at the root. This covers `.rockbox`, `.sldp`, `.coverflow`, `.q2`, `.spotify`,
  `.tidal`, `.photos`, `.books`, `.ratings.tsv`, `.scrobbler.log`, `._*`,
  `.DS_Store`, `.Spotlight-V100`, `.fseventsd`, `.Trashes`;
- at the root: `update.tar`, `update.tar.part`, `update.bin`, `recovery-update`, `Q2Pod`,
  `EQ`, `Podcasts`, `Audiobooks`, `Photos`, `Books`, `Videos`, `Radio`,
  `lockscreenimage`, `battery-log.txt`, plus every player's
  `System Volume Information` and `$RECYCLE.BIN` (`ReservedItemRules.common`);
- anywhere: `database.ignore`, `database.unignore` (also on every Rockbox
  player, where they are Rockbox's database markers);
- any name containing `librespot`.

The reserved folders QueueSync may change are `Audiobooks/`, `Podcasts/` and
`Photos/`, and only on a profile with the `audiobooks` / `podcasts` /
`photos` block (Q2 Pod), by each kind's `ContentFolderRule`. For audiobooks, `PathGuard` allows creating
`Audiobooks/` and `Audiobooks/<book>/`, writing an audio file directly in a
book folder, and deleting such a file or an empty book folder. Hidden items,
names reserved anywhere and deeper paths stay refused there
(`ReservedItemRules.isReservedInside`). Which files to change comes from the
manifest's `audiobooks` records (`Core/SyncEngine/AudiobookSync.swift`), so
only books QueueSync copied are ever replaced or removed. `Podcasts/` works the
same way, one level of show folders (`Podcasts/<show>/<episode file>`,
`DeviceProfile.contentFolderRule(for:)`), with the manifest's `podcasts` records
(`Core/SyncEngine/PodcastSync.swift`). A show folder may also hold files
from the q2-podcasts card app or the user: a file already at an episode's
name counts as that episode on the card and is never overwritten or removed.

The photos folder is the `photos` block's `folderName`, and it may be one
of the firmware's reserved root names (the definition checker allows it for
audiobooks, podcasts and photos): the Walkman E390 uses Sony's `PICTURE`
and the Innioasis G3 Android's `Pictures` (#187), both reserved, so the
owner's own pictures there are never touched. `Photos` below stands for
whichever folder the block names.

`Photos/` (#68, the `photos` block; its rule allows loose files and no cover) is the
third: Q2 Pod's All Photos shows photos loose in `Photos/` and in each album
folder directly inside it, so `PathGuard` allows creating `Photos/` and
`Photos/<album>/`, writing a `.jpg`/`.jpeg`/`.png` file at either level, and
deleting such a file or an (empty) album folder. Nothing deeper, no other
file types, nothing hidden (Q2 Pod's own `.photos` cache is at the card
root and stays reserved). `PhotoPlanner` (`Core/SyncEngine/PhotoSync.swift`)
decides which photos go where: under "All photos and albums" each user album
is a folder and photos in no album are loose, so All Photos shows the whole
library; under "Selected albums" only ticked albums (Hidden included if
ticked), with "Automatically include photos from" photos loose unless a ticked
album brings them. Every photo is a JPEG named `<YYYY-MM-DD> <original
name>.jpg`. A photo in two albums is two files. The manifest's `photos`
records are keyed by `"assetID|albumID"` (one per photo per folder); only
recorded files are ever replaced or removed, and a new photo takes a free
name rather than overwrite anything. A recorded photo is redone when it was
edited (edit dates compared to the whole second, since the manifest's ISO 8601
dates drop Photos' fractions), its file is missing or a different size, or its record says
`fullResolution` (a copy from the dropped "Include full-resolution photos",
#129: players show a photo fitted to their screen, so it's redone as a
screen-size copy). The `photos` block's limits (`maximumPerAlbum`,
`maximumAlbums`; none when `nil`) give `PhotoPlan.overLimit` /
`tooManyAlbums` warnings; everything is still copied. Copy sizes are
estimates (`PhotoPlanner.estimatedCopyBytes(for:)`: 120 KB measured at
750 × 580, scaled by the output size's area). `SyncExecutor` step 5d
removes (only with the user's "remove" choice, like podcasts; an automatic
sync waits for review), then asks its `photoRenderer` (`PhotoRendering`:
encoded bytes or a drawn `CGImage` per asset) for each photo and makes the
card file with `PhotoImage`: fits the profile's `photos.outputSize`, upright, baseline RGB JPEG at 0.85 with no metadata (no location).
The real file size goes in the `PhotoRecord`. A photo the renderer can't
supply counts in `SyncReport.photosNotRead` and is left for the next sync.
One that `PhotoRendering.isDeleted` says is gone from the library counts in
`deletedPhotos` instead (#403); with limited access or an unavailable library
it can't tell, and says no.
Redone photos replace their file in place, so `SyncSafety` counts
`PhotoPlan.bytesFreedByUpdates`; `CapacityEstimate` has `photoBytes` (from
`PhotoPlanner.wantedKeys`) and `toFreeBytes` (`PhotoPlanner.bytesFreedByResizing`:
what redoing old full-resolution copies at screen size frees, taken out of
`photoBytes` and added to `freeAfterBytes`; the bar's Free part leaves it out
so the parts add up, #126), fed by `DeviceView`'s capacity bar once the
library has been read (`MusicTabCache.Key` compares
`PhotoLibraryModel.loadCount`, not the whole library). The Photos tab's
footer size is `PhotoPlanner.cardBytes`: the manifest's `cardSize` for
photos already on the card, the estimate only for the rest ("about" only
then, #107).

In the app, `App/PhotosAccess.swift` asks macOS once with its privacy prompt
(`PHPhotoLibrary.requestAuthorization(for: .readWrite)`, the only level macOS
offers; nothing ever calls `performChanges`). `App/PhotoKitSource.swift` is
the `PhotoSource` (every photo, hidden included; Favorites, Recently
Added, the photo media types, Hidden and user albums inside folders; shared
albums left out). Each photo's original file name
and type come from `PHAssetResource.assetResources(for:)`, a few ms per
photo (about 10 of the 12 s a 5,000-photo library takes), so they're kept in
`Core/Models/PhotoNameCache.swift` by asset ID (an original never changes)
and only new photos are looked up (a refresh of that library: 0.8 s, mostly
the album walk; the lookups don't go faster spread over the cores). While
it looks photos up it reports a `PhotoReadProgress` (done of total, every
100 photos) through `loadPhotos(progress:)`, from its background thread;
`PhotoLibraryModel.readProgress` and `SyncCoordinator.showPhotoReadProgress`
hop each one to the main actor and drop late or out-of-order ones, and the
views show `PhotoReadProgressView` (in `Views/PhotoBrowserView.swift`, the
same in the Photos browser, the player page's Photos tab and the sync
sheet): a `ProgressRing` with its percentage, `PhotoReadProgress.title`
("Reading your Photos library…") over `countLine` ("1,200 of 5,000
photos"), then `onceNote` in caption size saying it happens once; a spinner
in the ring's place when there's no count (#232). The cache is also saved every
30 s during the lookups (not more often: each save rewrites the whole
file), so a first read that's cut short carries on next time. Each read logs its timings (category `photos`). It is
also the `PhotoRendering` (synchronous `PHImageManager` requests with network access, so iCloud-only photos download: a drawn image
fitting the output size it's given).
`App/PhotoLibraryModel.swift` holds the last read for the views. A sync reads
through its own source and hands each list it trusts to the audiobook, podcast
and photo models (`SyncCoordinator.onAudiobooksRead`, `onPodcastsRead`,
`onPhotosRead`, set by `AutoSyncController`), so the open tab and the capacity
bar show it (#292). A read that failed, or whose health check did, isn't handed
over, and a list handed over takes the place of a model's own read still running.
`SyncCoordinator.prepare` reads the library when photos are on (with photos
off it plans every recorded photo as a `photosOff` removal without reading
it), scans `Photos/` with loose files, calls `PhotoPlanner.plan` and hands the
source to `SyncExecutor.photoRenderer` through `SyncPreview`. No access, a
read error or an unsafe health check leaves photos on the card as they are,
with a note. The Photos tab is `DevicePhotosView`; the sidebar's Photos ›
Albums is `PhotoBrowserView` (see Views). The Photo Info preview comes from
`PhotoKitSource.thumbnail(for:side:)`, an async request that never downloads
from iCloud.

**Audiobook covers** (#82): `BooksList.audiobook` asks `EmbeddedArtwork.exists`
of a copyable book's first two parts and keeps the first with a picture as
`Audiobook.artworkFileURL` (a book's parts share their art; Books.plist's
`cover-image-path` is only set for ebooks).

**Podcasts** (#20) are read, never written, from the Podcasts app's group
container (`~/Library/Group Containers/243LU875E5.groups.com.apple.podcasts`),
allowed once with a read-only bookmark (`App/PodcastsAccess.swift`).
`ApplePodcastsSource` lists the downloaded files in `Library/Cache`
(`<ZUUID>.<ext>`) and describes each from `Documents/MTLibrary.sqlite`,
opened `mode=ro` (it's safe while Podcasts runs): `ZMTEPISODE` joined to
`ZMTPODCAST`. A show's artwork comes from the app's image cache,
`Library/Cache/Assets/Artwork/[Show-]<md5>-<W>x<H>-bb.heic`, where `<md5>`
is the MD5 of the show's `ZARTWORKTEMPLATEURL` (the address ending
`{w}x{h}bb.{f}`; `ZIMAGEURL`'s MD5 matches nothing)
(`PodcastArtworkCache`: the largest sharp copy per show, no links, nothing
outside the folder; seen at 600x600 for every show), as
`PodcastShow.artworkURL`; nothing is downloaded. Only `ZPLAYSTATE` tracks
played state reliably (0 played, 1 in progress, 2 unplayed). The database
has no episode length (no `ZDURATION` on macOS 27.2), so `PodcastDurations`
reads each downloaded file's length with AVFoundation's quick estimate
(`AVURLAsset.load(.duration)`, 8 files at a time) for the Length column
(#110); an unreadable file is 0 and shows no length. Each file read, or
not, is reported through `loadPodcasts(progress:)` as a
`PodcastReadProgress` (done of the files with a row); the listing and the
database read before it are quick and uncounted (#235).
`PodcastLibraryModel.readProgress` and `SyncCoordinator.showPodcastReadProgress`
hop it to the main actor and drop late or out-of-order counts, copying the
Photos read, and the views show `PodcastReadProgressView` (in
`ProgressRing.swift`: the browser, the player page's tab and the sync sheet)
and `SidebarReadingStatus` (the footer). Apple Books does the same with
`loadAudiobooks(progress:)`, `AudiobookReadProgress` (books checked of the
books in `Books.plist`) and `AudiobookReadProgressView`. A file with no row is left out; video and protected
(`ZDRMKEYURI`) episodes are listed but can't sync. `SyncCoordinator.prepare`
reads it fresh at each sync and calls `PodcastPlanner.plan`; on a read error
it plans no podcast changes and says why in `SyncPlan.unreadSources` (books
and photos too), which Ready to Sync and Sync Complete show (#259). A kind
that's switched on but may not be read is also in `SyncPlan.accessNeeded`:
Ready to Sync (and Already Up to Date, the same view) shows it as a row with
the tab's own Allow Access, green once given, and Check Again takes Sync's
and Done's place (`SyncPreviewView.checkAgain`: close, then `startSync` with
review). Sync Complete keeps the plain line. `accessNeeded` also stops Sync
Now and auto-sync (`AutoSyncPolicy`); a failed read alone doesn't. With
anything in `unreadSources` and nothing to sync, the title is Can't Check
Everything (`SyncPlan.nothingToSyncTitle`, for auto-sync's notification too)
(#267). On the Innioasis Y1
and Y2, podcasts share the `Audiobooks` folder with books (#184: they keep
your place nowhere else). `PlayerDefinitionChecker` allows that one shared
folder (audiobooks and podcasts only), and `SharedSpokenFolder`
(AudiobookSync.swift) keeps the two apart there: `SyncCoordinator` passes
`AudiobookPlanner.plan(…showFolders:)` every recorded episode's folder and
`PodcastPlanner.plan(…bookFolders:)` every recorded, copied or adopted
book's, so a new book never goes into (or adopts) a show's folder and a new
show never goes into a book's ("Title (2)" instead). Removals are per file
from the manifest, so neither kind ever deletes the other's files. What's chosen
(`PodcastSelection`, #90) is the episodes `PodcastRule` covers in each
chosen show (when `autoCopy` is on) plus hand-ticked `episodeIDs`. A rule
like "3 most recent" needs the show's other episodes, so everything goes
through `chosenIDs(in:)` / `episodes(from:)` / `skipped(from:)`, never one
episode alone: the planner, `CapacityEstimate`, `PodcastMarks` and the tab.
The rule counts only copyable episodes (`canSync`); undated ones count as
oldest. Old settings decode `unplayedOnly` into the rule (`.allUnplayed` or
`.all`). Removals (episode no longer downloaded; `notTicked`: not ticked by
hand and its show isn't ticked, since the manifest doesn't record whether an
episode came by hand or by rule, #112; `autoCopyOff`; `notCovered` by the
rule; podcasts off) are removed at the next sync, like songs (#244).

### Custom players

The custom player wizard ("Custom player wizard", #12; docs/PLAYERS.md §9)
makes `PlayerDefinition`s with `origin: .custom`, ID `custom.<UUID>` and one
firmware, `standard`.

- **`CustomPlayerDraft`** holds the wizard's answers (names, icon, ticked
  features, audio formats, folders, playlist type, path style, mount path, line ending,
  loading, screen, instructions) and builds `definition`. It starts blank
  (exFAT and FAT32, 255-byte names, the standard free space), as a safe
  copy of a built-in firmware or another custom player (`start(from:)`), or
  from a saved player (`init(editing:)`, ID kept). A copy drops the
  catalog-only `minimumAppVersion` and `retired`. `starts(in:)` lists every
  firmware of every built-in player, even one with a single firmware
  (`start(copying:firmware:)`, "Player · Firmware").
  `init(otherFirmwareOf:catalog:)` is the setup sheet's "Other or modified
  firmware…" (docs/PLAYERS.md §8.1): a copy of the player's first firmware,
  named "<player> (Other firmware)", keeping its short name and icon.
  `basedOnChoices(for:in:)` lists what that firmware can be based on (#48):
  each of the player's own firmwares, then Rockbox (`rockbox.other`'s
  firmware, a `Start` with `hardware` set to this player, unless it
  already lists Rockbox), then Not sure (a `Start` with `musicOnly`: the
  first firmware's music feature only). A `hardware` start takes the
  firmware's features and instructions but the hardware player's identity,
  storage and photo screen size, drops drive mount paths, and leaves alone
  the union of both firmwares' reserved items. Facts it doesn't ask
  (playlist limits, cover size, audiobook limits) are carried from the
  starting point. Whatever it starts from, the definition has no extensions
  or USB signatures, looks for card-only music only in its music folder,
  and photos are sized at twice the screen. A copy keeps its source's
  reserved items, uses `.queuesync`, and drops connect steps and other text
  naming the source player. `problems` gives the checker's problems in the
  wizard's words (all of them, for Review); `problems(on:)` only those
  `page(for:)` assigns to one page (`CustomPlayerDraft.Page`, which the
  wizard uses as its page list): each page shows them under **Before
  Continuing** and greys out Continue (`canContinue`; Name just waits for
  both names), #195. The wizard is a fixed 520 × 640 sheet (#209): header
  at the top, the page's `boxedForm` (a grouped `Form` that scrolls when
  taller than the room) in the middle, then the problem box
  (`problemBox`: Before Continuing, Review's Before Saving, or a red
  Couldn't Save) pinned above a `Divider` and the buttons. The problem box
  sits outside the form on purpose: a section added or removed above the
  rows rebuilt them and dropped the focus of the field being typed in.
  `scrollIndicatorsFlash` was tried and showed nothing in this sheet. `answerProblems` adds what the
  checker can't see: **In their own folder** with no name would save as an
  empty `folderName`, i.e. the top of the card. The checker's `badMountPath`
  carries the drive's role, so the message names the card or the built-in
  memory; `playlistExample` (and `playlistBuiltInExample`, a song in
  built-in memory, only for `.absolute` with built-in storage) uses
  `PlaylistWriter.devicePath`.
  Playlist answers (#163): `playlistPlace` (`.folder`, or `.cardTop`, saved
  as an empty `folderName`); `pathStyle` `.relative`, `.cardRoot` (saved as
  `.absoluteDevicePath(mountPoint: "")`), `.absolute` or `.driveLetter`
  (`.windowsDrive`, upper-cased); `usesBackslashes`; `includesByteOrderMark`.
  `loadAnswers` reads every style back, so a copy writes exactly what its
  source writes (before #163 a drive-letter copy fell back to relative).
- **`CustomPlayerStore`** loads and saves `players.json` beside
  `devices.json` (schema version 1, unknown fields kept, a newer file read
  but never written). It refuses a player that isn't custom or that the
  checker rejects, and refuses to delete one a saved card uses.
  `save(_: [PlayerDefinition])` saves several in one write (an import),
  all or none.
- **`CustomPlayerTransfer`** (#18; docs/PLAYERS.md §15 item 2) is import
  and export. `CustomPlayerFile` is the file: plain JSON with `kind`
  `"queuesync.players"`, `formatVersion` 1, the exporting `appVersion`, the
  owner's optional `notes` (firmware, what they tested: for a
  contribution) and `players`, the same `PlayerDefinition`s as
  `players.json`; unknown fields kept; other JSON, a newer format or no
  players is refused (`CustomPlayerFileError`). One format serves a
  contribution to the catalog repo's `contributions/` (§16.7) and a
  backup. `CustomPlayerImport.plan` trusts nothing in the file: each
  player is `.new`, `.alreadySaved`, `.clash` with a saved player of the
  same ID, or `.refused` with reasons (built-in origin or a non-`custom.`
  ID, any checker problem, an ID repeated in the file). Replace on a clash
  is offered only if `CustomPlayerChanges.refusals` allows it when a card
  uses the saved player; Keep Both gives the copy a new ID and a numbered
  name nobody has ("Name 2"). `playersToSave(choices:allNames:)` turns
  the choices into the players `DeviceMonitor.importCustomPlayers` saves.
- **`PlayerCatalog.withCustom(_:)`** is the built-in players, then the
  custom ones, leaving out any that isn't custom, fails the checker, or
  reuses an ID. `DeviceMonitor.catalog` is built from it at launch and
  rebuilt by `saveCustomPlayer` / `deleteCustomPlayer`, which also re-read
  the connected card's profile (a running sync keeps the profile its path
  guard started with). `KnownDevice.profile(in:)` and `anySyncs(_:catalog:)`
  take the catalog with no default, so nothing reads the built-in players
  alone by mistake.
- **`CustomPlayerChanges`** compares the saved and edited player: `list`
  says what changes at the next sync; `refusals`, `isFolderLocked(_:)`,
  `isPlaylistFolderLocked` and `isPlaylistTypeLocked` cover what can't
  change while a card uses the player. The engine finds its files by path,
  and the path guard refuses changes outside the profile's current folders,
  so a renamed folder (or another playlist file type) would leave the old
  files stranded; there's no mover.
- **`PlayerDefinitionProblem.message(forCustomPlayer:)`** says "This player"
  where a built-in player's message names the firmware.
- **Views:** `CustomPlayerWizard` (pages Your Player, Features,
  Audio Formats, Folders, Playlists, Song Paths, Screen, Review; Save
  waits for no problems; Review is two boxes, Player and Syncs, kept short
  for small screens). Your Player (`Page.name`, #212) is Start From's
  sections (`startSections`, new players only) above the name and icon;
  picking a start never touches the name or icon (`CustomPlayerDraft.start(from:)`
  fills only the answers after them). Editing shows just the name and icon,
  titled Name and Icon. Step numbers come from `pages`, so a new player has
  5 to 8 steps and an edited one 4 to 7. The page's name is the bold heading, the wizard's title and
  step number the line under it (#191). Every page is `boxedForm`: a
  `.formStyle(.grouped)` form of sections with a header and a `footnote`
  footer, copying the device page's General tab, sized like
  `AutoSyncAnswersSheet` (scrolling off, `fixedSize` vertically), in a
  520 pt sheet (#150). Features copies the General tab's Covers box (**Add
  covers** and a **Read from** menu); Audio Formats keeps
  tick boxes (`.toggleStyle(.checkbox)`). A choice on a page greys the fields that don't apply instead of
  hiding them, so the sheet keeps its height (#164); Folders names each folder in a bordered field (`folderField`) and
  uses a **Put playlists** menu (`CustomPlayerDraft.PlaylistPlace`: own
  folder, top of the card, or the music folder, which saves the music
  folder's name as the playlist folder; #163); every typed answer
  is in a bordered field (`textField`, `numberField`). Playlists is Playlist
  Files, Rarely Needed and, under **I import them** only, a **Reminder After
  Each Sync** box: a wide field for `playlistImport`, the step added after a
  sync, whose placeholder is the default step (`defaultImportStep`).
  Song Paths is its own page (so neither is too tall for a small screen):
  **Paths start from** (each choice finishes its sentence), the player's names for the card and its built-in memory
  only for `.absolute`, the drive letter only for `.driveLetter`, and an
  Example box (`playlistExample`, plus `playlistBuiltInExample`). No
  page asks for the library step (#192): `CustomPlayerDraft.libraryScan` is
  still copied by Start From and kept when editing, just not shown, so a
  blank player gets the general line. Start From copies `NewDeviceSheet`: a `PlayerChooserField`
  with `blankTitle` "From Scratch" (shown while none is chosen) and
  `blankButtonTitle` "Start from Scratch", a bottom-left button in the
  chooser that picks no player and closes it (#189); the list holds only
  players and opens with nothing selected unless a player is chosen. The caption under
  it (`startCaption`, one line) invites a copy while blank, then says which player the next pages
  are filled in from; its help tag (`startHelp`) says what a copy never does. Every wizard footer is one
  line, with detail in help tags (#241); then a built-in
  player's firmwares as radio buttons; `CustomPlayerDraft.start(player:firmware:in:)`
  turns the two choices into one of `starts(in:)`. Opened for "Other or
  modified firmware…", that player's radio buttons are the "Based on"
  choices (`basedOnChoices`) instead. It is opened from `NewDeviceSheet`'s chooser's **Set Up a Custom
  Player…** button and "Other or modified firmware…" row (the latter focuses the suggested
  name and explains it on Your Player) and from `AppSettingsView`'s Custom Players section (New…, a short title so no button is cut off, each `fixedSize` (#193); Edit…,
  Delete, which is off while a card uses the player; the list allows
  several selected, and Edit… and Delete want exactly one). Import… and
  Export… there open `CustomPlayerTransferSheets`: Export lists the
  selected players (all with none selected), takes optional notes, links
  to the catalog's CONTRIBUTING page and saves with `NSSavePanel`; Import
  reads the file chosen in `NSOpenPanel`, shows each player's outcome with
  a Keep Both / Replace picker for clashes (Keep Both to start, so nothing
  saved is lost), and imports. Player › New Custom Player…
  sets `AppNavigation.newPlayerRequested` and opens Settings, which opens
  the wizard and clears it; Player › Edit Players… just opens Settings
  (dimmed with no custom players).

### Audio formats

"Audio formats per player" (#13; docs/PLAYERS.md §5.1). A player lists the
formats it plays in `MusicFeature.playableFormats` (`AudioFormat`: MP3, AAC,
ALAC, WAV, AIFF, the only formats Apple Music, Apple Books and Podcasts
give (`AudioFormat.all`), plus FLAC, which QueueSync only writes (#129;
`AudioFormat.known` is all six, in the order shown); a struct so an
unknown name still loads; missing from a saved file → all five; the
checker refuses an empty list), exposed as `DeviceProfile.playableFormats`.
Built-in players play all five, except the Innioasis Y1 and Y2 (MP3, AAC,
FLAC), the Snowsky players (MP3, AAC, WAV, and FLAC on the Echo Mini and
Echo), the Fosi Audio DAP Neo (MP3, AAC, FLAC, WAV), SanDisk's stock Clips (Sport
Plus: MP3, AAC, FLAC, WAV; Sport: MP3, AAC, FLAC; Jam: MP3, AAC) and
Lotoo's PAW 6000 and PAW GT2 (MP3, AAC, FLAC, WAV; the PAW Pico and the
Cowon Plenue D2 play all five and FLAC; the Plenue D2's AAC carries an
`appNote`, as only a review, an owner and a retailer report it) and the
Shokz OpenSwim Pro (MP3, AAC, FLAC, WAV, at most 24-bit and 96 kHz), the
HumanWare Victor Reader Stream 3 (MP3, AAC, FLAC, WAV) and the Mechen M30
(MP3, FLAC, WAV, AIFF: its AAC plays in mono only).

- **`AudioFiles.recognisedExtensions`** (Core/Models) is the fixed list of
  audio extensions used to *recognise* audio on the card, in Apple Books
  and in Podcasts (was `CardScanner.audioExtensions`). It says nothing
  about what a player plays.
- **`AudioOutputChooser`** (Core/SyncEngine/AudioOutput.swift) is the one
  place that picks a file's `AudioOutput`: `.copy(cardExtension:)` or
  `.skip(CantPlay)`. A player playing all five gets every file unopened.
  Otherwise `AudioFormat.candidates(forExtension:)` tells the format; an
  MPEG-4 file is read by `AudioFormatReader` (Core/Library, AudioToolbox's
  `kAudioFilePropertyDataFormat`, cached by URL and modified date) only
  when the player plays exactly one of AAC and ALAC. A format that can't
  be told is skipped. `CantPlay.reason` is "Can't play on {player}: ALAC".
- **Conversion (#14, #118, #129, #130):** `MusicConversion` (Core/Models, saved on
  `KnownDevice.musicConversion`, saved at once by
  `DeviceMonitor.setMusicConversion` like covers, not through Apply) holds
  the General tab's two switches (`Views/ConversionSection.swift`). Given one, `AudioOutputChooser.choose(for: Track)`
  returns `.convert(ConversionTarget)` for an unplayable song
  (`MusicConversion.unplayableTarget`: the saved target while the player
  plays it, else `AudioEncoders.firstChoice`: MP3 256 on a player that
  plays MP3 but not AAC, FLAC on a player that plays it but not ALAC, else
  the first of AAC 256, MP3 256, ALAC, FLAC, WAV it plays;
  `target` is `nil` until the user picks one) or a lossless / higher-bit-rate
  song (bit rate from `Track.bitRate`, else `AudioFormatReader.bitRate`),
  made in `MusicConversion.shrinkTarget`: the picked `shrinkFormat` (#166,
  `nil` until picked) while the player plays it, else
  `AudioEncoders.shrinkFormat` (AAC, else MP3 on a player without AAC), at
  `shrinkBitrate`. The menu lists AAC then MP3 groups with a divider. `AudioFormat.isLossyTarget` (AAC, MP3) marks the formats with a bit
  rate.
  The URL chooser books and episodes use ignores it. `SyncManifest.Entry`
  records `outputFormat`/`outputBitrate` (nil = plain copy, no format
  bump); the planner never adopts a song to convert and plans
  `SyncPlanner.outputChanged` updates when the boxes change (an extension
  change goes through `obsoletePath`). `CopyOperation.conversion` and
  `.bytes` (`ConversionEstimate`) feed the executor, capacity bar and
  progress (`totalBytesIsEstimate`). `CardFileSystem.convertFromMac` wraps
  `AudioConverter` (ExtAudioFile decode, AVAssetWriter encode and tags;
  see its header for why not AVAssetReader; FLAC is encoded by
  ExtAudioFile into a Mac temp file at the source's bit depth
  (`losslessBitDepth`: 16 or 24) and rate, then copied with `FLACTags`
  writing the tags and picture, #129; MP3 is encoded by LAME in
  `MP3Encoder.swift`, constant bit rate, with the LAME Info tag for
  gapless, then copied behind an ID3v2.3 tag from `ID3Tags`, #130) into
  a Mac temp file, which `copyFromMac` then puts on the card (#346: the
  encoder goes back to the file's header, so its bytes can't be hashed as
  they're written); after a converted song the manifest is saved within 10
  seconds instead of 30 (`SyncExecutor.convertedSaveInterval`).
  `SyncPlan.conversionSentence` adds "It converts N songs to <target>
  (about T)." as its own sentence after the preview summary's first
  (target only when all share one, time from
  `ConversionEstimate.mentionLimit`, 60 s, worded by
  `ConversionEstimate.wording`), and the sheet's Add and Update rows show
  ⟳ "Converted to …" or "Resampled" (`ConversionTarget.label(for:)`, #144).
  `AutoSyncPolicy` asks when `ConversionEstimate.seconds` passes 10
  minutes. The Mac's encoders don't
  exist in a sandboxed shell: try conversion in the app. LAME does, so
  `MP3ConversionTests` encode for real.
- **Audio limits (#165):** `AudioLimits` (Core/Players/PlayerDefinition.swift;
  `maximumSampleRate`, `maximumBitDepth`, both optional; coded flat in the
  `music` block; `.none` for most players) is `MusicFeature.limits` and
  `DeviceProfile.audioLimits`; the checker's `badAudioLimit` refuses a rate
  under 8 kHz or a depth other than 16 or 24 (`AudioLimits.bitDepths`).
  `AudioOutputChooser` takes the limits: `choose(for: Track)` turns a
  `.copy` into `.skip(CantPlay)` with `overLimit` ("24-bit, 96 kHz", from
  `AudioLimits.excess`) when the song is over them, using `Track.sampleRate`
  and, for lossless sources or an unknown rate, `AudioFormatReader.shape`
  (`AudioShape`: rate and bit depth from the header, cached; depth from
  `AudioShape.bitDepth(of:)`, shared with `AudioConverter.losslessBitDepth`).
  `playsEverything` is now all five formats *and* no limits; the URL
  chooser for books and episodes ignores limits. An over-limit lossless
  song in a format the Mac writes converts to its own format, else the
  usual target; every target is `ConversionTarget.limited(to:)`, which
  sets `ConversionTarget.limits` (`nil` for none, so targets compare as
  before) and is recorded as `SyncManifest.Entry.outputLimits`, so the
  planner doesn't re-make it. `AudioConverter` fits the rate with
  `AudioLimits.sampleRate(fitting:)`: lossless targets resample as they
  decode (`ExtAudioFile` client rate, mastering-quality resampler), AAC
  through the writer (after `aacSampleRate`), MP3 through LAME (after
  `mp3SampleRate`); the bit depth with `bitDepth(fitting:)`.
  ALAC, FLAC and WAV (#262) all take their depth that way, from
  `losslessBitDepth`. `ConversionEstimate.bytes` uses the fitted rate and,
  for WAV, the depth too: it reads the song's header once
  (`AudioFormatReader.shape`) when the song could be 24-bit and the player
  plays that. `AudioLimitsTests` (WAV needs no encoder, so it's converted
  for real there);
  `FLACConversionLimitTests` needs the Mac's encoders (skipped in the
  sandbox with "FLACConversion").
- **LAME (#130):** `Vendor/lame` holds LAME 3.100's encoder library
  unchanged, a `config.h` from its `configure`, and `LAME.h`, the app
  framework's umbrella header (`Vendor/lame/QUEUESYNC.md` says what's in
  and how to update it). The app builds it as the `LAME` framework target,
  embedded in `Contents/Frameworks` (LGPL: separate and replaceable);
  `Package.swift` builds the same sources as a C target for the tests.
  Both give Swift `import LAME`.
- **Songs:** `ResolvedSelection.unplayableTracks` (`Unplayable<Track>`) is
  apart from `skippedTracks` (availability) and isn't in `allSelectedIDs`,
  so copies already on the card become removals; `SyncPlan.unplayable`
  carries them to the sync sheet ("Can't Play on the …" section, counted
  under Can't Sync), the log (`SyncLog.describeUnplayable`) and the report
  (`unplayableSongs`…). `LibraryMarks` takes the chooser too, for the
  browsers' orange `speaker.slash` icon (`TableIcon.song(…cantPlay:)`).
  The Music tab's "can't be synced" popover groups them by reason.
- **Audiobooks and episodes:** `AudiobookPlanner.plan(…formats:)` leaves
  out a book with any part the player can't play, and
  `PodcastPlanner.plan(…formats:)` an episode; both are listed in
  `unplayable` and not kept, so their copies are removed. The capacity bar
  doesn't subtract them yet.
- **Wizard:** the Audio Formats page ticks `CustomPlayerDraft.playableFormats`;
  `CustomPlayerChanges.list` says which formats' files are removed (or sync
  again) when a used player's ticks change.

### Adding a player

1. Add its `PlayerDefinition` as `PlayerDefinitions/players/<id>.json` (ID
   `maker.model`), list the ID in `PlayerDefinitions/catalog.json` in the
   order the app lists players, and run `swift run make-players`, which
   writes `QueueSync/Core/Players/BuiltInPlayers.json` (never edit that
   file by hand: `PlayerSourcesTests` fails if it isn't what the sources
   make) and lists the players whose entries changed. A player on a
   platform that already has a family base in `PlayerDefinitions/bases/`
   names it (`"base": "<name>"`) and gives only what differs: its values
   win, objects merge key by key (feature blocks too), lists and values
   replace whole, firmwares match by `id`, `null` takes a base value away,
   and the base's text can say `{shortName}` and `{fullName}` (the rules
   are in `Tools/PlayerSources/PlayerSources.swift`). A report about one
   player goes in that player's file; a fact goes in the base only with
   family-wide evidence (the maker's platform documentation, or reports
   from two players), and the family's research note says which. An
   owner's report with proof (logs, what the Mac showed, a photo) on the
   players repo outweighs manuals and reviews: it changes that player's
   file at once, and the base by the same rule. Its icon
   (`identity.symbolName`, an SF Symbol) follows its shape, from the
   maker's photos: a full touchscreen `ipodtouch`; a screen with buttons
   or a wheel `ipod`; a clip, or a tiny or no screen, `ipodshuffle.gen4`;
   unknown or generic `music.note` (SF Symbols has no nano shape). In `BuiltInPlayers.swift`, give it a
   `PlayerID` constant (and `FirmwareID` constants for new firmwares), a
   `static let` look-up, and a place in `named`. Put
   what every firmware shares in `baseFeatures`; give each firmware only
   what differs. List the sources (`FactSource`) and mark guesses
   "UNVERIFIED". Give its storage facts and each feature block's limits
   (for a player with built-in memory and a card, `storage.drives` with
   each drive's mount path); JSON has no comments, so say where each
   number comes from in its research note (step 6). Leave a limit out
   when it isn't known. Leave out every feature block the
   player doesn't have (playlists too): its tab, settings and folders
   follow. Set `playlists.loading` to `.imported` only if the user imports
   playlists on the player, and give `Instructions.playlistImport`, the
   step Sync Complete shows. A firmware can override its base's `loading`,
   as the R1's stock firmware does (#24). A playlist's song paths are
   `.absoluteDevicePath` (from the player's own mount point; an empty
   mount point measures from the top of the card, `/Music/…`, on every
   drive), `.windowsDrive` or `.relative` (from the playlist file's folder,
   `../Music/…`; from inside the music folder, `Artist/…`).
   `format.usesBackslashes` writes `\` between folders (saved
   only when on; drive letters always use `\`). An empty `folderName` puts
   playlists at the top of the card (#163); the music folder's name puts
   them directly inside it (#180, Sony's Android Walkmans; #206, the
   Walkmans before Android). A feature
   that's on but rests on very thin evidence (one owner, one review, one
   retailer, undocumented song paths) carries
   `featureFacts.<feature>.appNote` (one line; more goes in `appNoteDetail`, its hover tip), shown on its tab of the player's page
   (`DeviceProfile.featureNotes`, `SyncSectionHeader.featureNote`; music
   and playlist notes share the Music tab, joined). One short sentence:
   "<Feature> on <player> are untested: <evidence>." No fix step: the
   sync sheet already shows the player's import and scan steps. Being
   untested alone isn't a reason (#207); it's a review call, not a test
   (the checker already refuses a guess for a feature that's on). Give `Instructions.coversNote` if covers need
   a step on the player. A Rockbox player copies an existing Rockbox
   entry's firmware block (values are repeated, not shared) and gets a row
   in the drift table in `BuiltInPlayerCatalogTests`.
2. Give each firmware a `featureFacts` entry for all six features
   (`FeatureKey`: music, playlists, album covers, audiobooks, podcasts,
   photos), saying how it's known (`FeatureFact`: a `FactSource.Kind`, a
   short note for docs/COMPATIBILITY.md, an optional date). Facts from research are
   fine: `.documented` (the maker's or firmware author's docs) or
   `.userReports` (forums, reviews) for a feature that's on, which the
   table marks 🔶. `.checkedOnDevice` (✅) once it's been seen on a real
   player. `.guess` only for a feature that's off (❓, "might work"): the
   checker refuses a guess for a feature that's on. An absent feature
   with any other kind shows ❌, with its note ("needs Q2 Pod").
3. Add the player to the lists in `docs/COMPATIBILITY.md` (**Every
   player**, by hand) and, for a new maker, to the README's **Players**.
   Then regenerate that page's capability table (the block between
   `<!-- capability-table:start -->` and `<!-- capability-table:end -->`):

       QUEUESYNC_UPDATE_TABLE=1 swift test --filter CapabilityTable

   `CapabilityTable` (in the test target) builds one row per firmware
   of each built-in player, one column per feature plus the audio formats,
   and a legend. Custom players are left out. Without the variable,
   `CapabilityTableTests` fails when the page differs and prints the
   expected table.

   Then add its folder names to `Tests/CardNames.txt`, also for a new
   firmware, drive or feature:

       QUEUESYNC_ADD_CARD_NAMES=1 swift test --filter CardNames

   `CardNamesTests` (#389) fails when a recorded folder name, hidden folder
   or playlist file type changed or is gone, since a card in use can't follow
   that (docs/PLAYERS.md §9, "Renaming folders"). The switch only adds; a
   recorded name is edited by hand, after deciding what happens to those cards.
4. Run `swift test`: `BuiltInPlayerCatalogTests` checks the JSON decodes
   to `BuiltInPlayers.all`, the file is exactly what encoding it writes,
   it has a `catalogVersion`, the look-ups match it, and Rockbox entries
   haven't drifted; `PlayerTests` checks the IDs are unique and runs the
   checker and the save/load round trip over every built-in player, `CapabilityTableTests` checks
   every firmware has a fact for every feature, and the sync engine's
   tests run for each of its firmwares on their own (`SyncProfiles`,
   below). Test the player's facts in a suite named after it: the
   formats it plays and its cover style on each firmware (no shared
   table lists them, #169), its reserved items and anything else of its
   own (`ReservedItemTests` in
   `Tests/QueueSyncCoreTests/DeviceTests.swift` holds the Q2's,
   `HiByR1Tests.swift` the R1's).
5. A new firmware for an existing player is one more `FirmwareDefinition`.
6. Document what was verified in `docs/DEVICE_CHECKS.md`. Research for a
   new player goes in `docs/research/<PLAYER>.md` (sources, answers, a
   device checklist, and a "Why the definition says what it does"
   section); `docs/research/HIBY_R1.md` is the example
   (`SHANLING_Q2.md` holds the Q2's reasons, `ROCKBOX.md` what every
   Rockbox player shares and "Other Rockbox player"), and
   `Scripts/make-r1-check-kit.sh` builds its test kit.
7. Give it a user guide page, `docs/guide/players/<maker>-<model>.md`,
   titled `# <its name>`: how to connect it and update its library, and
   anything else only it does. Link it from `docs/USER_GUIDE.md` (Contents,
   chapter 1, chapter 6) and add it to the app's resources in
   `QueueSync.xcodeproj/project.xcproj`. `UserGuideTests` fails until
   every built-in player has one (see `UserGuide`).

Saved formats (`devices.json`, the card's `manifest.json`, definitions)
keep fields they don't know: a type that is saved writes its own Codable
and calls `Decoder.unknownFields(besides:)` / `Encoder.encodeUnknownFields(_:)`.
Bump a schema version only for a change an older QueueSync couldn't read
safely; new fields don't need one.

---

## 5. Safety design

Defense in depth: several independent layers, each enough on its own.

### Layer 1 — App Sandbox (`Config/QueueSync.entitlements`)

| Entitlement | Why |
| --- | --- |
| `app-sandbox` | Turns the sandbox on. |
| `assets.music.read-only` | **Read-only** access to `~/Music` for ITLibrary and copying. There is deliberately no read-write variant. |
| `files.user-selected.read-write` + `files.bookmarks.app-scope` | Write access to the card you choose once in an Open panel, remembered with a security-scoped bookmark; the same for a Q2 Pod backup folder you choose instead of the default. Apple Books' folder (audiobooks) and the Podcasts app's group container are allowed the same way, each with a **read-only** bookmark (`App/BooksAccess.swift`, `App/PodcastsAccess.swift`), and so are drives and folders outside `~/Music` that hold songs (`App/SongFoldersAccess.swift`, #284). Q2 Sync's settings folder is allowed the same way, once, with no bookmark (`App/Q2SyncImport.swift`). |
| `personal-information.photos-library` | Reading the Photos library with PhotoKit, after macOS's own prompt (`NSPhotoLibraryUsageDescription`). macOS grants read-write; QueueSync never calls `performChanges` (`App/PhotosAccess.swift`). |
| `files.user-selected.executable` | Stops macOS adding `com.apple.quarantine` to files written to the card (exFAT would store it in `._` companion files that players list as broken songs). |
| `files.downloads.read-write` | Q2 Pod data backups into `~/Downloads/QueueSync Backups` (the default backup folder). Songs in Downloads aren't opened on the strength of it (`SongAccess`, #361). |
| `network.client` | The daily check for new QueueSync releases (`UPDATE_CHECK`, can be turned off), the optional GitHub firmware check, and Q2 Pod firmware downloads you start (GitHub). |

### Layer 2 — The single PathGuard

Every card change goes through `CardFileSystem`, which calls `PathGuard.check`
first. It resolves symlinks and `..` and refuses anything:

- **(a)** not strictly inside the confirmed card root (the root itself
  included);
- **(b)** on a volume that isn't the confirmed card (wrong UUID, startup disk,
  internal fixed disk, non-removable, non-FAT). Re-checked on **every** call;
- **(c)** under `~/Music` (the real one, not the sandbox container) or the
  Apple Music media folder, if macOS gives it (it doesn't now; a media folder on
  another drive is kept safe by (a), and by its read-only bookmark);
- **(d)** on the reserved-items list.

Plus: normal sync operations only inside `Music/`, `.queuesync/` and
`_explaylist_data/` (only `.m3u` files directly inside); deleting elsewhere
needs `.deleteConfirmedByUser`. The narrow exceptions are
`checkAppleDoubleCompanion`, which allows deleting the `._` companion of a song
QueueSync manages; `checkStrayAppleDouble`, for the end-of-sync sweep of other
`._` files in the folders QueueSync uses; and `Audiobooks/<book>/<audio file>`,
`Podcasts/<show>/<audio file>` and `Photos/[<album>/]<image>` on Q2 Pod,
plus exactly `cover.jpg` directly in a book or show folder (#81, #82)
(see §4).

Accented names: macOS's exFAT driver finds a name in either Unicode form but
deletes or renames it only in the form it was stored in. So every `unlink`,
`rmdir` and rename source goes through `CardFileSystem.inEitherNameForm`:
composed (NFC) first, then decomposed (NFD) on `ENOENT` (#26). `removeFile`
uses `unlink`, not `FileManager.removeItem` (which passed the NFD form), so its
errors are `POSIXError`. `ExFATNameTests` checks this on a real exFAT disk image
made with `hdiutil` (skipped if it can't be made); APFS ignores the form, so a
temp folder can't show it.

### Layer 3 — Sync rules

- Source files are opened read-only (`FileHandle(forReadingFrom:)`).
- Copies: temp file in `.queuesync/tmp` → flush → size check → keep dates → atomic
  rename. Photos, covers, playlists (#363) and the sync record (#349): temp
  file → flush → atomic rename. For the record the flush is a safeguard, not a
  cure for damaged records: macOS seems to write a file out when it's closed
  anyway, and a failing card, or one pulled during the rename, isn't covered.
- "Mac looks empty" guard before planning; a damaged manifest, or a card that can't be read, stops planning.
- A card's first sync is never applied automatically, whatever the answers
  (#380).
- What QueueSync put on the card and you no longer sync, or deleted from the
  Mac, is removed without asking, however much it is (#244, #322). Removals
  delete (there's no card trash).
- When most of the songs QueueSync put on the card aren't in the current Music
  library, Sync Now and automatic syncs stop at Ready to Sync, whatever the
  answers. Sync and Remove takes those songs off; Cancel changes nothing.
- Files QueueSync didn't put on the card are never overwritten and never removed
  unless you choose so.
- Auto-sync stops for anything needing review, and never ejects unless the
  player's answer chosen in advance says to (`AutoSyncAnswers`, #99). With
  `whenFinished == .eject` (#105), `AutoSyncController.ejectThenPost` ejects
  only after a clean finish (`.upToDate`, or `.finished` that succeeded with
  no card-only files left, and every library read: #267) and only if that player is still the one showing;
  `isEjectingWhenDone` holds the player queue until the eject is done, so
  the next turn can't switch players mid-eject. If the countdown ends another
  way (unplugged, ejected in Finder, the answer changed), it replaces the
  notification with one that only says how the sync ended, with Eject while
  the player is plugged in (#300). It counts down first
  (`ejectCountdownSeconds`, #126; `ejectCountdown` drives the menu bar's
  "Ejecting in…" and Stay Connected, and the `SYNC_EJECT_COUNTDOWN`
  notification has Stay Connected / Eject Now). `keepConnectedReason`
  (`KeepConnectedReason`, Core, #178) calls it off: cleared when an
  automatic sync starts, set through `keepConnected(_:detail:)` by Stay
  Connected, by pausing, or by any use of QueueSync (`watchForUse`:
  `didBecomeActive` plus a local mouse/key monitor). The first reason is
  kept and the "Kept connected" notification names it
  (`notificationLine`); every call is logged (subsystem
  `com.emediadesigns.QueueSync`, category `autosync`) with the key window
  or the event's window, and whether a countdown or automatic sync was
  under way, to trace an eject called off for no visible reason. `eject()` during the
  countdown sets `ejectsNow` instead, so it ejects through `ejectThenPost`.
  `isAutoSyncPaused` (#127, UserDefaults `autoSyncPaused`) makes
  `effectiveMode` turn Sync Automatically into Ask Me for every player
  without touching their settings. One notification says how
  it went. On the
  default answers it removes only what you no longer sync, as a sync you
  start does (#244); a blocker (space, library health) stops it whatever
  the answers.

### Development safety

Tests use temp folders and `FixtureLibrarySource` only. `PathGuard` takes an
injectable `homeMusicFolder` so tests never touch the real `~/Music`.

`AudioFormatTests` reads two committed samples, `Tests/QueueSyncCoreTests/Fixtures/aac.m4a`
and `alac.m4a` (a tenth of a second of silence, test resources in `Package.swift`), copied
into a temp folder. They're committed, not encoded at run time, because encoders don't exist
in a sandboxed shell; reading works there.

**Sync tests run for every player** ("Sync tests for every player", #11;
`docs/PLAYERS.md` §13). `Tests/QueueSyncCoreTests/TestProfiles.swift` holds
`SyncProfiles.all`: every firmware of every built-in player, plus the
sample custom players in `SamplePlayers` (music only; minimal, with
playlists relative to the playlist file; full, with every feature in
folders named unlike the Q2's, its own state folder and a 180-byte name
limit). The sync engine's suites (planner, executor, card-only files,
playlists, covers, audiobooks, podcasts, photos, the path guard and the
card layout) take a profile as a Swift Testing argument, `SyncProfiles.all`
or one that holds the feature (`holding(.photos)`, `withPlaylists`,
`importingPlaylists`, `withAlbumCovers`, `withFolderCovers`). A test
builds its card with `TestCard(profile:)` and its expected paths from the
profile (`profile.music("A/B/01 X.mp3")`, `profile.path(.podcasts, …)`,
`profile.playlistFile("Mix")`), and reads limits from the profile, so a
Q2 assumption left in the engine fails for the other profiles. Tests of
the Q2's own data (its photo box, its reserved items, its playlist
format) stay on `.q2Pod`. The app
never reads the library at app launch; it reads it when the window first shows
(after the first-launch notice) and when the Q2 connects.

---

## 6. Build, run and test

**Requirements:** a Mac with Apple silicon and macOS 15 (Sequoia) or later to run; Xcode 27.2 or later to build.

**Apple silicon only, on purpose (#275).** `ARCHS` is `arm64` in the project's
settings, so it covers the app and `LAME.framework`. macOS 26 is the last
version for Intel Macs, few Macs in use still have Intel (9.5% in the Steam
survey for November 2026, some of them too old for macOS 15), and there's no
Intel Mac to test on, while a sync can remove files from a card. The code still
built for `x86_64` in December 2026; removing the line brings Intel back.

**Run the app:** open `QueueSync.xcodeproj` in Xcode, select the **QueueSync**
scheme and **My Mac**, press ⌘R.

**Install in /Applications:** `Scripts/install.sh` quits a running copy,
builds the Release configuration into `build/Release-DerivedData`, and
replaces `/Applications/QueueSync.app`. Use the installed copy day to day (for
auto-sync and Open at login), and avoid running a Debug copy from Xcode at the
same time, as both share the same bundle identifier.

**App icon:** drawn in code by `Scripts/make-app-icon.swift` (a blue sound
wave inside a gray circle of two sync arrows on a near-black tile; each
arrow widens from `tailWidth` to `neckWidth`, its tail fades in from
transparent through an angular mask, set by `fadeShare`, and its rounded
head turns inward along the circle);
`Scripts/make-app-icon.sh` regenerates every size in
`QueueSync/Assets.xcassets/AppIcon.appiconset`. Then run
`swift Scripts/make-readme-art.swift` so the logo images pick it up.

**README and User Guide images:** in `docs/images`, each as a `-dark` and a
`-light` PNG, 1800 pixels wide, shown to match the reader's GitHub theme. The
hero is a window screenshot with the logo and tagline added; the rest are plain
window screenshots, taken on disk images set up as players, all at one window
size (1566 × 986 points). The logo images
aren't shown at the moment.
`social-dark-preview.png` (2560 × 1280) is the picture GitHub shows when the
repository is linked, with the same window as the dark hero; it only takes
effect once uploaded in the repository's Settings › General › Social preview,
which needs a public repository.

**Build from Terminal:**

```bash
xcodebuild -project QueueSync.xcodeproj -scheme QueueSync -configuration Debug -derivedDataPath build/DerivedData build
```

**Build flags.** QueueSync has one build, the direct download (Developer
ID): scheme **QueueSync**, configurations Debug and Release, flags
`FIRMWARE_INSTALL`, `CATALOG_UPDATE` and `UPDATE_CHECK`, entitlements
`Config/QueueSync.entitlements`. `FIRMWARE_INSTALL` is kept as a switch so
firmware installs can be turned off in one place if they ever have to be.

The flags are Swift compilation conditions, set per configuration in the
project file (only as `[config=…]` keys: at target level a plain key wins
over a config-specific one, and a wildcard only works at the end of the
name, as in `Debug*`). `FIRMWARE_INSTALL` brings in Install Firmware…, the
firmware checks and everything that downloads, checks or places firmware;
`UPDATE_CHECK` brings in Check for Updates… and the automatic check for new
versions. The code is left out with `#if`, never switched off at
run time, so a build without a flag has none of it: whole files (each says so under
BUILDS in its header) and their call sites, kept to a few helpers such as
`AutoSyncController.isInstallingFirmware`. What stays in every build:
`update.tar` is still reserved (`ReservedItemRules`), `FirmwareImageInfo` and
`PendingFirmwareInstall` stay in saved records, and firmware detection (Q2 Pod
or stock) is unchanged. `BuildFeatures.installsFirmware` is for wording and
links that differ, such as "How to Get Q2 Pod" on the Q2 Pod-only tabs
(the firmware's `howToGetURL` in its definition, `KindNeedsFirmwareView`). `Package.swift` defines all three flags, so `swift test`
covers everything.

Compile-check both before a commit touching flagged code (each bare, the
second with its own derived data so it doesn't rebuild the first): the normal
build, which has every flag, and a build with none (firmware off):

```bash
xcodebuild -quiet -project QueueSync.xcodeproj -scheme QueueSync -configuration Debug -derivedDataPath build/DerivedData build
xcodebuild -quiet -project QueueSync.xcodeproj -scheme QueueSync -configuration Debug -derivedDataPath build/DerivedData-NoFlags "SWIFT_ACTIVE_COMPILATION_CONDITIONS=DEBUG" build
```

**Run the unit tests** (Core only, about 530 tests, most of the sync ones
once per player, a few seconds):

```bash
swift test
```

**Signing:** the project signs locally ("Sign to Run Locally",
`CODE_SIGN_IDENTITY = -`). With local signing, macOS may ask again for Apple
Music access after each rebuild, and the login item may need approval. The
Hardened Runtime is on in the project, but a Release build signed locally won't
open with it: macOS refuses the bundled LAME library, which has no Team ID. So
`Scripts/install.sh` builds with `ENABLE_HARDENED_RUNTIME=NO`; do the same for
any other Release build without a Developer ID. `Scripts/release.sh` keeps it on.

**Releasing:** only the direct download. `Scripts/release.sh` builds the Release configuration signed
with your **Developer ID Application** certificate, has Apple notarize it with
`notarytool`, staples the ticket, and writes `build/release/QueueSync.zip`
and a `.sha256` checksum. The zip's name stays the same in every release, because
the website's Download button opens `releases/latest/download/QueueSync.zip`. The script's header lists the one-time setup
(certificate, and a `notarytool store-credentials` profile). It reads the Team ID
from the certificate, asks for the profile's name once and remembers it in
`~/.config/queuesync/notary-profile`; neither is stored in the project, and
`TEAM_ID` and `NOTARY_PROFILE` override them. A Developer ID
signature shows the account holder's name, and keeping the same Team ID across
releases keeps the app's identity stable, so users aren't asked to grant
access to the Music library and the card again. Steps for a release: bump the
app's `MARKETING_VERSION`, commit, push, run `Scripts/release.sh --draft`, then
write the notes and publish the draft on GitHub. `--draft` uploads the zip and
checksum to a draft release, or replaces them in an existing one, and never
publishes. It stops before building if `gh` isn't signed in, the copy doesn't
match `main` on GitHub, or the version is already published or tagged. So don't
tag by hand: publishing the draft creates the tag `v<version>`. The tag must
match `MARKETING_VERSION`: running apps compare the latest release's tag with
their own version, so a tag ahead of it keeps offering the update to people
who already have it. Marking the release as a pre-release keeps it from being
offered.

**Project file:** Xcode 27 stores the project as `QueueSync.xcodeproj/project.xcproj`
(JSON-style). The app target compiles the whole `QueueSync/` folder, so new files
there are picked up automatically.

**Testing with real hardware:** use a throwaway Music library (hold **Option**
while opening Music → **New Library…**) and a spare card. See
`docs/DEVICE_CHECKS.md` for what to verify on a real Q2.

---

## 7. Where logs, settings and data live

Paths on the Mac are inside the app's sandbox container,
`~/Library/Containers/com.emediadesigns.QueueSync/Data/`:

| What | Where |
| --- | --- |
| Known devices (player, firmware), selections, auto-sync mode, bookmarks | `Library/Application Support/QueueSync/devices.json` |
| Players you set up (custom player definitions) | `Library/Application Support/QueueSync/players.json` |
| The player chosen on the welcome page | UserDefaults `ChosenPlayerID` |
| Each Q2's last known contents (song IDs, dates) for the library browser | `Library/Application Support/QueueSync/Card Contents/<volume UUID>.json` |
| Photos' original file names and types, so the library reads fast | `Library/Application Support/QueueSync/Photo Names.json` |
| Sync logs | `Library/Application Support/QueueSync/Logs/` (General tab → Card → **Show Logs in Finder**) |
| Preferences | `Library/Preferences/com.emediadesigns.QueueSync.plist`: `acknowledgedLibraryNotice` (the welcome sheet's last page), `showTipsAgain` (until the next launch), `reviewBeforeSync` (the Sync button's menu, #247), `showMenuBarCloseNotice`, `syncScripts` (when each script runs), `audiobooksUseFileTags` (#147), `checkFirmwareUpdates`, `latestFirmwareReleases`, `lastFirmwareCheck`, `notifiedFirmwareReleases` (both by "player/firmware"), `checkForAppUpdates`, `skippedAppRelease` |
| Q2 Pod data backups | `<backup folder>/<card> <date>/` (default `~/Downloads/QueueSync Backups`; a chosen folder's bookmark is `podBackupsFolderBookmark` in UserDefaults) with `backup.json` and `About this backup.txt` |
| Firmware downloads | a temporary folder, deleted after copying to the card |
| Diagnostics | Console.app, subsystem `com.emediadesigns.QueueSync` (counts only, no song names or paths). Category `library`: every Music library read logs "Library read: …" at each step (opening `ITLibrary`, songs listed, every 2,000 songs with how many file locations were remembered or asked of Music, playlists, whole read), plus a retry waiting on a read that stopped moving and that read finishing late (#216). `log show --last 1h --predicate 'subsystem == "com.emediadesigns.QueueSync" AND category == "library"'` in Terminal shows them |

On the card:

| What | Where |
| --- | --- |
| Synced music | `Music/<Album Artist>/<Album>/<disc-track> <Title>.<ext>` |
| Playlists | `_explaylist_data/<Name>.m3u` |
| Manifest | `.queuesync/manifest.json`: managed songs (`entries`), playlist files (`playlistFiles`), playlist fingerprints for quick imports (`playlistDigests`), QueueSync's album covers (`albumCovers`), and for every file it wrote a `stamp`, its SHA-256 and date on the card, for Verify Card (`CardStamp`, #346; a playlist's is in `playlistStamps`, as `playlistDigests` says what was put up for import, not what's on the card) |
| Album covers (optional) | `Music/<Album Artist>/<Album>/cover.jpg` |
| Book and show covers (optional, Q2 Pod) | `Audiobooks/<Book>/cover.jpg`, `Podcasts/<Show>/cover.jpg` |
| Firmware waiting to install | `update.tar` at the card root |
| Temp files | `.queuesync/tmp/` (cleaned every sync) |

---

## 8. Troubleshooting

| Symptom | Cause and fix |
| --- | --- |
| "QueueSync Can't Read Your Music" | Turn on QueueSync in System Settings › Privacy & Security › Media & Apple Music, then **Check Again**. With local signing a rebuilt app counts as new, so the Allow Access page comes back. |
| "QueueSync isn't allowed to read your Music library" | The same, in Sync Stopped and the sidebar box's hover tip (`LibraryError.accessRefused`). |
| "QueueSync couldn't open your Music library" | Most likely the library's drive isn't connected (OSStatus 7011, #286). macOS's own error is in the log ("Library load failed", category `library`). |
| "Library appears to have no songs" | The "Mac looks empty" guard: check the right library is open in Music. |
| "QueueSync needs access to “Music Drive”" | The songs are outside `~/Music`: **Allow Access…** on the player's **Music** tab (`SongFoldersAccess`, #284). |
| Card never shows up | It must be removable, with a UUID, in a format some player reads (exFAT/FAT for the Q2). Check Disk Utility. If you clicked **Ignore This Drive**, use Settings (⌘,) → **Ask Again About Ignored Drives**. |
| "no longer has permission to use this card" | General tab → **Allow Access…**, select the card root. |
| "Your selection doesn't fit" | Deselect something, or allow removals in the preview. The app keeps the player's `reservedFreeBytes` free (200 MB on the Q2). |
| "Updating “…” needs about … more free space" | It fits afterwards, but not while the old copy is still there (#369). Deselect something, or free space on the card. |
| "record of this card is damaged" | `.queuesync/manifest.json` is corrupt. Delete it; the next sync re-adopts plain songs and audiobooks. Photos, playlists, converted songs and songs with an added cover can be copied again as "… (2)" (#153, gap 2). The User Guide has the steps. |
| `._` files on the card | Made by macOS (Finder copies, quarantine, or its `com.apple.provenance` tag on every file and folder an app makes, which can't be removed). QueueSync removes them next to every file it writes (covers, playlists and photos: together, after every 100 and once all of that kind are written or the sync stops, as creating a file right after deleting one can be slow on a nearly full card, #287), and at the end of each sync in all the folders it uses, with those folders' own at the top of the card and the one of its temp folder, `.queuesync/._tmp`; for others run `dot_clean -m /Volumes/<card>/<folder>`. |
| Songs don't appear on the Q2 | On the Q2, run Update Library (see the result sheet's steps). |
| Playlists don't import | Check `_explaylist_data/` on the card and the format notes in `docs/DEVICE_CHECKS.md`. |
| Auto-sync doesn't start | QueueSync must be running (menu bar), the Q2's setting must be **Ask** or **Sync Automatically**, and notifications allowed. |
| Firmware check fails | Needs internet; GitHub rate-limits anonymous requests (60/hour). Try later. |
| Tests fail on a fresh clone | Run `swift test` from the repository root (where `Package.swift` is). |

## Performance notes

- **Library groupings** (artists, albums, genres, playlists) and the
  library's song order are worked out once per `LibrarySnapshot`
  (`memoized`), off the main thread right after a read
  (`SelectionResolver.prepare`).
- **Music tab:** `MusicTabCache` keeps the resolved selection and the
  capacity estimate until the selection, library or card changes; the
  ticked set is built once per redraw.
- **Selection saves** are debounced (0.5 s after the last click);
  `DeviceMonitor.flushPendingSave()` saves at once before a sync, on
  disconnect and when the app quits.
- **The card's manifest** is read in the background (`reloadManifest`),
  and a read that finishes after the card changed is dropped.
- **Files deleted from the card** (#397): after each of those reads, and when
  QueueSync becomes active with other free space than at the last listing,
  `DeviceMonitor.listCard` runs `CardPresence.missingFiles` at low priority:
  the names in each folder that should hold a recorded file. On an old, slow
  USB card 3,600 files in 400 folders took 2 to 3 s right after mounting and
  0.13 s after that. It waits while `isCardBusy`, stops between two folders
  (an eject waits for the one being read), and drops its result when the
  record is read again. A folder that can't be read means unknown, so its
  files count as there. `cardMissingFiles` is used only by the capacity bar
  (`CapacityEstimate.compute(missing:)`) and the marks' `CardContentsRecord`;
  everything else goes by the whole `cardManifest`, which this never changes.
- **The capacity bar during a sync** (#398): free space falls while files are
  copied, but the record is read again only at the end, so copied files counted
  twice. `CapacityBarHold` keeps what the bar knows of the card (sizes, record,
  missing files) from `DeviceMonitor.syncStarted(on:)` until
  `syncEnded(on:)`, which `SyncCoordinator.finish` calls however the sync ended,
  and the read of the record after it, or until the card goes. `DeviceView`
  draws the bar from `barCard`, so To add still follows changed choices; the
  free space under the player's name and everything the sync uses stay live.
- **Library browser and Music tab:** the lists are `NSTableView`s with
  plain cells (`GroupTableView`, `TrackTableView`, `MediaTableView` for
  books, episodes and photos, and the Q2 tabs'
  `ChecklistTableView`): a screenful of reused cells however
  long the list, instead of a hosted SwiftUI view per cell (a sample of a
  5-second hang showed all of it tearing those down). Data changes redraw
  rows in place; only a different list reloads. The marks' task key holds
  the card record's identity, not its song IDs, and `GroupRow` compares
  only what it shows.
- **Card scans:** one whole-card listing per plan, plus one listing each of `Audiobooks/` and `Podcasts/` (reserved roots), shared by their planners and the folder covers; `ReservedItemRules`
  keeps its lowercased name sets from `init`, as it's checked per file.
- **Sync:** the manifest is saved every 30 s (not every 25 songs), plus at
  most twice before new covers and playlists are written, and each album
  cover is made inside its own autorelease pool.

