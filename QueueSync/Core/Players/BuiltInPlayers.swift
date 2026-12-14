//
//  BuiltInPlayers.swift
//  QueueSync › Core › Players
//
//  PURPOSE
//  The players that come with QueueSync. Their definitions are the entries
//  of `BuiltInPlayers.json` (read by `BuiltInPlayerCatalog`): the same
//  `PlayerDefinition` type, checker and code paths a custom player uses.
//  This file names their IDs and gives each a look-up, so code can say
//  `BuiltInPlayers.shanlingQ2`.
//
//  TO ADD A PLAYER
//  Add its entry to `BuiltInPlayers.json` (in the order the app lists it),
//  give it an ID constant and a look-up below, and run the tests: the
//  checker and the round-trip tests run over every built-in player. Give
//  every firmware a `featureFacts` entry for each feature (researched facts
//  are fine: `documented` or `userReports`), then regenerate the README's
//  capability table. Why each value is what it is goes in the player's
//  notes in `docs/research/`. See docs/CODE_GUIDE.md › "Adding a player".
//
//  Anything marked "UNVERIFIED" in the notes still needs checking on a real
//  player.
//

import Foundation

extension PlayerID {
    /// Shanling Q2.
    static let shanlingQ2: PlayerID = "shanling.q2"
    /// HiBy R1.
    static let hibyR1: PlayerID = "hiby.r1"
    /// SanDisk Sansa Clip+ (on Rockbox).
    static let sansaClipPlus: PlayerID = "sandisk.clip-plus"
    /// SanDisk Sansa Clip Zip (on Rockbox).
    static let sansaClipZip: PlayerID = "sandisk.clip-zip"
    /// Apple iPod 5th generation (Video, 5G and 5.5G), on Rockbox.
    static let iPodVideo: PlayerID = "apple.ipod-video"
    /// Apple iPod classic (6G, 6.5G and 7G), on Rockbox.
    static let iPodClassic: PlayerID = "apple.ipod-classic"
    /// Apple iPod mini (1G and 2G, one USB ID), on Rockbox.
    static let iPodMini: PlayerID = "apple.ipod-mini"
    /// HiFi Walker H2 and Surfans F20 (the AIGO Eros Q's hardware), on
    /// Rockbox.
    static let hifiWalkerH2: PlayerID = "hifiwalker.h2"
    /// Innioasis Y1, on its own firmware.
    static let innioasisY1: PlayerID = "innioasis.y1"
    /// Innioasis Y2, on its own firmware (its card only, for now).
    static let innioasisY2: PlayerID = "innioasis.y2"
    /// Snowsky Echo Mini, on its own firmware (its card only, for now).
    static let snowskyEchoMini: PlayerID = "snowsky.echo-mini"
    /// Snowsky Echo, on its own firmware (its card only, for now).
    static let snowskyEcho: PlayerID = "snowsky.echo"
    /// Snowsky Disc, on its own firmware.
    static let snowskyDisc: PlayerID = "snowsky.disc"
    /// Snowsky Echo Nano, on its own firmware (its card only, for now).
    static let snowskyEchoNano: PlayerID = "snowsky.echo-nano"
    /// Fosi Audio DAP Neo, on its own firmware (its card only).
    static let fosiDAPNeo: PlayerID = "fosi.dap-neo"
    /// Sony's Walkmans before Android (NW-A30, A40, A50, ZX300, WM1A/WM1Z),
    /// on Sony's own firmware: built-in memory and the card.
    static let sonyWalkman: PlayerID = "sony.walkman"
    /// Sony's NW-E390 series Walkmans (E393, E394, E395 and the L bundles),
    /// on Sony's own firmware: built-in memory only.
    static let sonyWalkmanE390: PlayerID = "sony.walkman-e390"
    /// Cowon Plenue D2, on Cowon's own firmware: built-in memory and the card.
    static let cowonPlenueD2: PlayerID = "cowon.plenue-d2"
    /// SanDisk Clip Sport Plus, on SanDisk's own firmware: built-in memory only.
    static let clipSportPlus: PlayerID = "sandisk.clip-sport-plus"
    /// SanDisk Clip Sport, on SanDisk's own firmware: built-in memory and the card.
    static let clipSport: PlayerID = "sandisk.clip-sport"
    /// SanDisk Clip Jam, on SanDisk's own firmware: built-in memory and the card.
    static let clipJam: PlayerID = "sandisk.clip-jam"
    /// Lotoo PAW 6000, on Lotoo's own firmware: the microSD card only.
    static let lotooPAW6000: PlayerID = "lotoo.paw-6000"
    /// Lotoo PAW GT2 (and Gold Touch, Gold Touch Titanium, Mjolnir), on
    /// Lotoo's own firmware: the SD card only.
    static let lotooPAWGT2: PlayerID = "lotoo.paw-gt2"
    /// Lotoo PAW Pico, on Lotoo's own firmware: built-in memory only.
    static let lotooPAWPico: PlayerID = "lotoo.paw-pico"
    /// Shokz OpenSwim Pro, on Shokz's own firmware: built-in memory only.
    static let shokzOpenSwimPro: PlayerID = "shokz.openswim-pro"
    /// HumanWare Victor Reader Stream 3, on HumanWare's own firmware: its
    /// SD card in a card reader only (MTP over USB).
    static let victorReaderStream3: PlayerID = "humanware.victor-reader-stream-3"
    /// Mechen M30, on Mechen's own firmware (its card only).
    static let mechenM30: PlayerID = "mechen.m30"
    /// Shanling M0 Pro, on Shanling's own firmware (MTouch).
    static let shanlingM0Pro: PlayerID = "shanling.m0-pro"
    /// Shanling M1 Plus, on Shanling's own firmware (MTouch).
    static let shanlingM1Plus: PlayerID = "shanling.m1-plus"
    /// HiBy R3 II (2025), on HiBy's own firmware (not the 2023 R3 II).
    static let hibyR3II2025: PlayerID = "hiby.r3ii-2025"
    /// HiBy R3 Pro II, on HiBy's own firmware.
    static let hibyR3ProII: PlayerID = "hiby.r3proii"
    /// TempoTec Variations V1, on TempoTec's own firmware (HiBy OS, X1600E base).
    static let tempotecV1: PlayerID = "tempotec.variations-v1"
    /// TempoTec V3 Blaze, on TempoTec's own firmware (HiBy OS, X1600E base).
    static let tempotecV3Blaze: PlayerID = "tempotec.v3-blaze"
    /// Hidizs AP80 Pro-X, on Hidizs's own firmware (HiBy OS on an X1000).
    static let hidizsAP80ProX: PlayerID = "hidizs.ap80-pro-x"
    /// Hidizs AP80 Pro Max, on Hidizs's own firmware (HiBy OS, X1600E base).
    static let hidizsAP80ProMax: PlayerID = "hidizs.ap80-pro-max"
    /// Surfans F28, on Surfans's own firmware (HiBy OS on an X1000E).
    static let surfansF28: PlayerID = "surfans.f28"
    /// AiMoonsa B27, on its own firmware (Budget MP3 family; its card only).
    static let aimoonsaB27: PlayerID = "aimoonsa.b27"
    /// AGPTEK M3, on its own firmware (Budget MP3 family; its card only).
    static let agptekM3: PlayerID = "agptek.m3"
    /// Ruizu X02, on its own firmware (Budget MP3 family; its card only).
    static let ruizuX02: PlayerID = "ruizu.x02"
    /// FiiO's Android players (JM21, M21, M23, M27 and others; card reader only).
    static let fiioAndroid: PlayerID = "fiio.android"
    /// HiBy's Android players (R4, R6 III, M300 and others; card reader only),
    /// not the ones on HiBy OS.
    static let hibyAndroid: PlayerID = "hiby.android"
    /// Sony's Android Walkmans (A100 and A300 series, ZX500, ZX700, WM1AM2 and
    /// others; card reader only), not the older ones that are drives.
    static let sonyAndroid: PlayerID = "sony.android"
    /// Shanling's Android players (M3 Ultra, M6 Ultra, M8T and others; card
    /// reader only), not its MTouch players.
    static let shanlingAndroid: PlayerID = "shanling.android"
    /// iBasso's Android players (DX180, DX260, DX340 and others; card reader
    /// only), not the DX120 and older, which run Mango OS alone.
    static let ibassoAndroid: PlayerID = "ibasso.android"
    /// Astell & Kern's Android players (SP3000, SE300, SR35, KANN and others;
    /// card reader only), not the AK100, AK120 and AK Jr.
    static let astellKernAndroid: PlayerID = "astellkern.android"
    /// Cayin's Android players (N6iii, N3Ultra, N30LE and N8ii; card reader
    /// only).
    static let cayinAndroid: PlayerID = "cayin.android"
    /// Innioasis's G3, an Android player (card reader only); not the Y1 and
    /// Y2, which aren't Android.
    static let innioasisG3: PlayerID = "innioasis.g3"
    /// Any other Android player (card reader only).
    static let androidPlayer: PlayerID = "android.other"
    /// Any other player running Rockbox.
    static let rockboxPlayer: PlayerID = "rockbox.other"
}

extension DriveID {
    /// A player's built-in memory, beside its `card`.
    static let builtIn: DriveID = "internal"
}

extension FirmwareID {
    /// The Q2's own firmware.
    static let q2Stock: FirmwareID = "stock"
    /// DiamondBond's Q2 Pod custom firmware for the Q2.
    static let q2Pod: FirmwareID = "q2pod"
    /// The R1's own firmware (HiBy OS).
    static let r1Stock: FirmwareID = "stock"
    /// Tartarus6's Sonix Player custom firmware for the R1.
    static let r1Sonix: FirmwareID = "sonix"
    /// The Y1's own firmware.
    static let y1Stock: FirmwareID = "stock"
    /// The Y2's own firmware.
    static let y2Stock: FirmwareID = "stock"
    /// Snowsky's own firmware, on the Echo Mini, Echo, Disc and Echo Nano.
    static let snowskyStock: FirmwareID = "stock"
    /// Fosi's own firmware on the DAP Neo.
    static let fosiStock: FirmwareID = "stock"
    /// Sony's own firmware on the Walkmans before Android.
    static let sonyWalkmanStock: FirmwareID = "stock"
    /// Sony's own firmware on the NW-E390 series.
    static let sonyWalkmanE390Stock: FirmwareID = "stock"
    /// Cowon's own firmware on the Plenue D2.
    static let cowonStock: FirmwareID = "stock"
    /// SanDisk's own firmware on the Clip Sport Plus, Clip Sport and Clip Jam.
    static let sanDiskStock: FirmwareID = "stock"
    /// Lotoo's own firmware on the PAW 6000, PAW GT2 family and PAW Pico.
    static let lotooStock: FirmwareID = "stock"
    /// Shokz's own firmware on the OpenSwim Pro.
    static let shokzStock: FirmwareID = "stock"
    /// HumanWare's own firmware on the Victor Reader Stream 3.
    static let humanWareStock: FirmwareID = "stock"
    /// Mechen's own firmware on the M30.
    static let mechenStock: FirmwareID = "stock"
    /// Shanling's own firmware (MTouch) on the M0 Pro and M1 Plus.
    static let mTouchStock: FirmwareID = "stock"
    /// HiBy's own firmware (HiBy OS) on the R3 II (2025) and R3 Pro II.
    static let hibyStock: FirmwareID = "stock"
    /// TempoTec's own firmware (HiBy OS) on the Variations V1 and V3 Blaze.
    static let tempotecStock: FirmwareID = "stock"
    /// Hidizs's own firmware (HiBy OS) on the AP80 Pro-X and Pro Max.
    static let hidizsStock: FirmwareID = "stock"
    /// Surfans's own firmware (HiBy OS) on the F28.
    static let surfansStock: FirmwareID = "stock"
    /// The maker's own firmware on the Budget MP3 players (B27, M3, X02).
    static let budgetMP3Stock: FirmwareID = "stock"
    /// The Android a player came with, on the Android (card reader) family.
    static let androidStock: FirmwareID = "stock"
    /// HiFi Walker's own firmware on the H2 / Surfans F20 (#54).
    static let h2Stock: FirmwareID = "stock"
    /// Rockbox, the open-source firmware, on any player that runs it.
    static let rockbox: FirmwareID = "rockbox"
}

/// The players built into QueueSync.
enum BuiltInPlayers {

    /// Every bundled built-in player, in the order the app lists them: the
    /// entries of the bundled `BuiltInPlayers.json`. The app's catalog,
    /// firmware install and firmware wording read `ActivePlayerCatalog`
    /// instead, which a downloaded catalog can update (#50).
    static let all: [PlayerDefinition] = bundled.players

    /// The bundled catalog: its `catalogVersion` and players.
    static let bundled: BuiltInPlayerCatalog.Contents = {
        do {
            return try BuiltInPlayerCatalog.load()
        } catch {
            // The file ships inside the app and the tests check it, so this
            // is a broken build, not something a user can cause.
            fatalError("Couldn't read BuiltInPlayers.json: \(error)")
        }
    }()

    /// The built-in player with this ID. Only for the IDs named in this
    /// file, which the tests check are all in the catalog.
    static func player(_ id: PlayerID) -> PlayerDefinition {
        guard let player = all.first(where: { $0.id == id }) else {
            fatalError("BuiltInPlayers.json has no player \(id)")
        }
        return player
    }

    /// Shanling Q2, running Shanling's stock firmware or Q2 Pod.
    static let shanlingQ2 = player(.shanlingQ2)
    /// HiBy R1, running HiBy's stock firmware or Sonix Player.
    static let hibyR1 = player(.hibyR1)
    /// SanDisk Sansa Clip+, running Rockbox.
    static let sansaClipPlus = player(.sansaClipPlus)
    /// SanDisk Sansa Clip Zip, running Rockbox.
    static let sansaClipZip = player(.sansaClipZip)
    /// Apple iPod 5th generation (iPod Video: the 5G and 5.5G), running
    /// Rockbox.
    static let iPodVideo = player(.iPodVideo)
    /// Apple iPod classic (6G, 6.5G and 7G), running Rockbox.
    static let iPodClassic = player(.iPodClassic)
    /// Apple iPod mini (1G and 2G), running Rockbox.
    static let iPodMini = player(.iPodMini)
    /// HiFi Walker H2 and Surfans F20 (the AIGO Eros Q's hardware), running
    /// Rockbox.
    static let hifiWalkerH2 = player(.hifiWalkerH2)
    /// Innioasis Y1, on its own firmware.
    static let innioasisY1 = player(.innioasisY1)
    /// Innioasis Y2, on its own firmware (its card only, for now).
    static let innioasisY2 = player(.innioasisY2)
    /// Snowsky Echo Mini, on its own firmware (its card only, for now).
    static let snowskyEchoMini = player(.snowskyEchoMini)
    /// Snowsky Echo, on its own firmware (its card only, for now).
    static let snowskyEcho = player(.snowskyEcho)
    /// Snowsky Disc, on its own firmware.
    static let snowskyDisc = player(.snowskyDisc)
    /// Snowsky Echo Nano, on its own firmware (its card only, for now).
    static let snowskyEchoNano = player(.snowskyEchoNano)
    /// Fosi Audio DAP Neo, on its own firmware (its card only).
    static let fosiDAPNeo = player(.fosiDAPNeo)
    /// Sony's Walkmans before Android, on Sony's own firmware.
    static let sonyWalkman = player(.sonyWalkman)
    /// Sony's NW-E390 series Walkmans, on Sony's own firmware.
    static let sonyWalkmanE390 = player(.sonyWalkmanE390)
    /// Cowon Plenue D2, on Cowon's own firmware.
    static let cowonPlenueD2 = player(.cowonPlenueD2)
    /// SanDisk Clip Sport Plus, on SanDisk's own firmware.
    static let clipSportPlus = player(.clipSportPlus)
    /// SanDisk Clip Sport, on SanDisk's own firmware.
    static let clipSport = player(.clipSport)
    /// SanDisk Clip Jam, on SanDisk's own firmware.
    static let clipJam = player(.clipJam)
    /// Lotoo PAW 6000, on Lotoo's own firmware.
    static let lotooPAW6000 = player(.lotooPAW6000)
    /// Lotoo PAW GT2 family, on Lotoo's own firmware.
    static let lotooPAWGT2 = player(.lotooPAWGT2)
    /// Lotoo PAW Pico, on Lotoo's own firmware.
    static let lotooPAWPico = player(.lotooPAWPico)
    /// Shokz OpenSwim Pro, on Shokz's own firmware.
    static let shokzOpenSwimPro = player(.shokzOpenSwimPro)
    /// HumanWare Victor Reader Stream 3, on HumanWare's own firmware.
    static let victorReaderStream3 = player(.victorReaderStream3)
    /// Mechen M30, on Mechen's own firmware (its card only).
    static let mechenM30 = player(.mechenM30)
    /// Shanling M0 Pro, on Shanling's own firmware (MTouch).
    static let shanlingM0Pro = player(.shanlingM0Pro)
    /// Shanling M1 Plus, on Shanling's own firmware (MTouch).
    static let shanlingM1Plus = player(.shanlingM1Plus)
    /// HiBy R3 II (2025), on HiBy's own firmware (not the 2023 R3 II).
    static let hibyR3II2025 = player(.hibyR3II2025)
    /// HiBy R3 Pro II, on HiBy's own firmware.
    static let hibyR3ProII = player(.hibyR3ProII)
    /// TempoTec Variations V1, on TempoTec's own firmware.
    static let tempotecV1 = player(.tempotecV1)
    /// TempoTec V3 Blaze, on TempoTec's own firmware.
    static let tempotecV3Blaze = player(.tempotecV3Blaze)
    /// Hidizs AP80 Pro-X, on Hidizs's own firmware.
    static let hidizsAP80ProX = player(.hidizsAP80ProX)
    /// Hidizs AP80 Pro Max, on Hidizs's own firmware.
    static let hidizsAP80ProMax = player(.hidizsAP80ProMax)
    /// Surfans F28, on Surfans's own firmware.
    static let surfansF28 = player(.surfansF28)
    /// AiMoonsa B27, on its own firmware (Budget MP3 family; its card only).
    static let aimoonsaB27 = player(.aimoonsaB27)
    /// AGPTEK M3, on its own firmware (Budget MP3 family; its card only).
    static let agptekM3 = player(.agptekM3)
    /// Ruizu X02, on its own firmware (Budget MP3 family; its card only).
    static let ruizuX02 = player(.ruizuX02)
    /// FiiO's Android players (card reader only).
    static let fiioAndroid = player(.fiioAndroid)
    /// HiBy's Android players (card reader only).
    static let hibyAndroid = player(.hibyAndroid)
    /// Sony's Android Walkmans (card reader only).
    static let sonyAndroid = player(.sonyAndroid)
    /// Shanling's Android players (card reader only).
    static let shanlingAndroid = player(.shanlingAndroid)
    /// iBasso's Android players (card reader only).
    static let ibassoAndroid = player(.ibassoAndroid)
    /// Astell & Kern's Android players (card reader only).
    static let astellKernAndroid = player(.astellKernAndroid)
    /// Cayin's Android players (card reader only).
    static let cayinAndroid = player(.cayinAndroid)
    /// Innioasis's G3, an Android player (card reader only).
    static let innioasisG3 = player(.innioasisG3)
    /// Any Android player that has no definition of its own (card reader only).
    static let androidPlayer = player(.androidPlayer)
    /// Any player running Rockbox that has no definition of its own.
    static let rockboxPlayer = player(.rockboxPlayer)

    /// Every player this file names, in the order the app lists them.
    static let named: [PlayerDefinition] = [shanlingQ2, hibyR1, sansaClipPlus, sansaClipZip, iPodVideo,
                                            iPodClassic, iPodMini, hifiWalkerH2, innioasisY1, innioasisY2, snowskyEchoMini,
                                            snowskyEcho, snowskyDisc, snowskyEchoNano, shanlingM0Pro,
                                            shanlingM1Plus, hibyR3II2025, hibyR3ProII, tempotecV1, tempotecV3Blaze,
                                            hidizsAP80ProX, hidizsAP80ProMax, surfansF28, aimoonsaB27, agptekM3, ruizuX02, fosiDAPNeo,
                                            sonyWalkman, sonyWalkmanE390, cowonPlenueD2,
                                            clipSportPlus, clipSport, clipJam,
                                            lotooPAW6000, lotooPAWGT2, lotooPAWPico, shokzOpenSwimPro, victorReaderStream3,
                                            mechenM30,
                                            fiioAndroid, hibyAndroid, sonyAndroid, shanlingAndroid, ibassoAndroid,
                                            astellKernAndroid, cayinAndroid, innioasisG3, androidPlayer, rockboxPlayer]
}
