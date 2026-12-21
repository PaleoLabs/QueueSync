//
//  ConversionSection.swift
//  QueueSync › Views
//
//  PURPOSE
//  The General tab's Conversion section (#14, #118), where Finder keeps
//  "Convert higher bit rate songs" on an iPod's General tab. Like Covers,
//  it's saved as soon as it changes and takes effect at the next sync.
//  Songs only: audiobooks and podcast episodes are never converted.
//
//  SHOWN
//  "Convert songs the … can't play" only on a player that doesn't play all
//  five formats and plays one the Mac writes; "Convert higher bit rate
//  songs" only on a player that plays AAC or MP3; its menu lists AAC, then
//  MP3, at each bit rate, whichever the player plays (#130, #166). Neither:
//  no section.
//

import SwiftUI

struct ConversionSection: View {

    let connected: ConnectedDevice
    let devices: DeviceMonitor

    private var conversion: MusicConversion { connected.device.effectiveMusicConversion }
    private var playable: [AudioFormat] { connected.profile.playableFormats }
    private var player: String { connected.profile.playerShortName }

    /// What songs the player can't play can become, in menu order: AAC
    /// and MP3 at each bit rate, then lossless formats the player plays
    /// (Apple Lossless, FLAC, WAV).
    private var unplayableTargets: [ConversionTarget] {
        AudioEncoders.targets(playable: playable).flatMap { format in
            format.isLossyTarget ? AudioEncoders.aacBitrates.map { ConversionTarget(format: format, bitrate: $0) }
                                 : [ConversionTarget(format: format, bitrate: nil)]
        }
    }

    private var offersUnplayable: Bool {
        !AudioFormat.all.allSatisfy(playable.contains) && !unplayableTargets.isEmpty
    }

    /// What "higher bit rate" songs can become, by format: AAC, then MP3,
    /// each at every bit rate, for the formats the player plays (#166).
    private var shrinkGroups: [[ConversionTarget]] {
        [AudioFormat.aac, .mp3].filter(playable.contains).map { format in
            AudioEncoders.aacBitrates.map { ConversionTarget(format: format, bitrate: $0) }
        }
    }

    private var offersShrinking: Bool { !shrinkGroups.isEmpty }

    private func update(_ change: (inout MusicConversion) -> Void) {
        var copy = conversion
        change(&copy)
        devices.setMusicConversion(copy)
    }

    var body: some View {
        if offersUnplayable || offersShrinking {
            Section {
                if offersUnplayable { unplayableRows }
                if offersShrinking { shrinkRows }
            } header: {
                Text("Conversion")
            } footer: {
                Text("Songs only, about 2 seconds each to convert.")
                    .help("Songs are converted on the way to the card; your files on the Mac aren't changed. Audiobooks and podcast episodes are never converted. Changing these re-makes the converted songs at the next sync, or copies the originals back when you turn conversion off.")
            }
            .disabled(!connected.device.effectiveSelection.isEnabled)
        }
    }

    @ViewBuilder
    private var unplayableRows: some View {
        let targets = unplayableTargets
        let shown = conversion.unplayableTarget(playable: playable) ?? targets[0]
        Toggle("Convert songs the \(player) can't play", isOn: Binding(
            get: { conversion.convertUnplayable },
            set: { on in update { $0.convertUnplayable = on } }))
            .help("Songs in a format the \(player) can't play are converted instead of left out.")
        // Only while it's on, rather than a greyed-out row.
        if conversion.convertUnplayable {
            Picker("Convert to", selection: Binding(
                get: { shown },
                set: { target in update { $0.target = target } })) {
                ForEach(targets, id: \.self) { target in
                    Text(target.displayName).tag(target)
                }
            }
        }
    }

    @ViewBuilder
    private var shrinkRows: some View {
        Toggle("Convert higher bit rate songs", isOn: Binding(
            get: { conversion.shrinkHighBitRate },
            set: { on in update { $0.shrinkHighBitRate = on } }))
            .help("Lossless songs, and songs above the bit rate below, get a smaller copy on the card, so more music fits.")
        let groups = shrinkGroups
        let shown = conversion.shrinkTarget(playable: playable) ?? groups[0][0]
        if conversion.shrinkHighBitRate {
            Picker("Convert to", selection: Binding(
                get: { shown },
                set: { target in
                    update {
                        $0.shrinkFormat = target.format
                        $0.shrinkBitrate = target.bitrate ?? MusicConversion.defaultBitrate
                    }
                })) {
                ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
                    if index > 0 { Divider() }
                    ForEach(group, id: \.self) { target in
                        Text(target.displayName).tag(target)
                    }
                }
            }
        }
    }
}
