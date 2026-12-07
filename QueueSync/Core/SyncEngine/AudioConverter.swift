//
//  AudioConverter.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Makes a converted copy of a song (#14, #118): AAC at a bit rate, Apple
//  Lossless or 16-bit WAV. Reads the Mac file, writes one output file; the
//  card-safe steps around it (temp folder, dates, rename) are in
//  `CardFileSystem.convertFromMac`.
//
//  HOW (from the spike on #14)
//  - Decode with `ExtAudioFile` to float32 interleaved PCM. Not
//    `AVAssetReader`: it drops ~1 ms off the end of ALAC songs, which
//    breaks gapless albums.
//  - Encode and tag with `AVAssetWriter`. AAC is constant bit rate, so
//    size estimates hold. The last buffer is trimmed to its real frame
//    count, or the output is padded.
//  - AAC's sample rate is capped at 48 kHz (88.2/176.4 → 44.1, 96/192 →
//    48); the writer resamples with exact length. ALAC and WAV keep the
//    source's rate.
//  - Tags: an MPEG-4 source's own tags are copied, minus its gapless
//    info (`iTunSMPB`), which the writer writes afresh. Other sources get
//    the library's tags plus the file's artwork. WAV gets no tags.
//    For embedded covers (#111) a cover is added when the file has none.
//  - Mono stays mono; more than two channels isn't converted.
//
//  NOTE
//  Audio encoders aren't available inside the Bash sandbox: try this in
//  the app or the Terminal panel.
//

import AudioToolbox
import AVFoundation
import CoreMedia
import Foundation

/// The library's tags for a song, written into converted files whose
/// source isn't MPEG-4 (an MP3's ID3 tags don't carry over by themselves).
struct ConversionTags: Sendable {
    var title: String
    var artist: String?
    var albumArtist: String?
    var album: String?
    var genre: String?
    var composer: String?
    var year: Int?
    var trackNumber: Int
    var discNumber: Int
    var discCount: Int
    var isCompilation: Bool

    init(_ track: Track) {
        title = track.title
        artist = track.artist
        albumArtist = track.albumArtist
        album = track.album
        genre = track.genre
        composer = track.composer
        year = track.year
        trackNumber = track.trackNumber
        discNumber = track.discNumber
        discCount = track.discCount
        isCompilation = track.isCompilation
    }
}

/// Why a conversion failed.
enum ConversionError: LocalizedError, Equatable {
    case unreadable(OSStatus)
    case tooManyChannels(Int)
    case writerFailed(String)

    var errorDescription: String? {
        switch self {
        case .unreadable(let status):
            return "The song file on your Mac couldn't be decoded (error \(status))."
        case .tooManyChannels(let count):
            return "Only mono and stereo songs can be converted; this one has \(count) channels."
        case .writerFailed(let reason):
            return "The song couldn't be converted: \(reason)"
        }
    }
}

enum AudioConverter {

    /// Frames decoded per buffer.
    private static let framesPerBuffer: UInt32 = 8192

    /// Converts `source` into a new file at `destination`.
    ///
    /// - Parameters:
    ///   - source: The Mac file. Opened read-only.
    ///   - destination: Where to write; must not exist. Its extension
    ///     doesn't matter (the file type is set explicitly).
    ///   - target: The format (and AAC bit rate) to write.
    ///   - tags: The library's tags, for sources that aren't MPEG-4.
    ///   - cover: A cover to add when the source has no artwork of its own
    ///     (embedded covers, #111). Never replaces the file's own.
    ///   - onFraction: Called with how much is done (0…1) after each buffer.
    /// - Throws: `ConversionError`, `CancellationError`.
    static func convert(_ source: URL, to destination: URL, target: ConversionTarget, tags: ConversionTags,
                        cover: Data? = nil, onFraction: (Double) -> Void = { _ in }) async throws {
        var opened: ExtAudioFileRef?
        let status = ExtAudioFileOpenURL(source as CFURL, &opened)
        guard status == noErr, let file = opened else { throw ConversionError.unreadable(status) }
        defer { ExtAudioFileDispose(file) }

        var sourceFormat = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        ExtAudioFileGetProperty(file, kExtAudioFileProperty_FileDataFormat, &size, &sourceFormat)
        var totalFrames: Int64 = 0
        size = UInt32(MemoryLayout<Int64>.size)
        ExtAudioFileGetProperty(file, kExtAudioFileProperty_FileLengthFrames, &size, &totalFrames)
        let channels = sourceFormat.mChannelsPerFrame, rate = sourceFormat.mSampleRate
        guard channels == 1 || channels == 2 else { throw ConversionError.tooManyChannels(Int(channels)) }

        // Decode to float32 interleaved PCM.
        var pcm = AudioStreamBasicDescription(
            mSampleRate: rate, mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked,
            mBytesPerPacket: 4 * channels, mFramesPerPacket: 1, mBytesPerFrame: 4 * channels,
            mChannelsPerFrame: channels, mBitsPerChannel: 32, mReserved: 0)
        let setStatus = ExtAudioFileSetProperty(file, kExtAudioFileProperty_ClientDataFormat,
                                                UInt32(MemoryLayout<AudioStreamBasicDescription>.size), &pcm)
        guard setStatus == noErr else { throw ConversionError.unreadable(setStatus) }
        var formatDescription: CMAudioFormatDescription?
        CMAudioFormatDescriptionCreate(allocator: nil, asbd: &pcm, layoutSize: 0, layout: nil, magicCookieSize: 0,
                                       magicCookie: nil, extensions: nil, formatDescriptionOut: &formatDescription)
        guard let formatDescription else { throw ConversionError.writerFailed("no audio format") }

        // The writer.
        let isWAV = target.format == .wav
        let writer: AVAssetWriter
        do { writer = try AVAssetWriter(outputURL: destination, fileType: isWAV ? .wav : .m4a) }
        catch { throw ConversionError.writerFailed(error.localizedDescription) }
        let input = AVAssetWriterInput(mediaType: .audio,
                                       outputSettings: outputSettings(target, source: sourceFormat))
        input.expectsMediaDataInRealTime = false
        guard writer.canAdd(input) else { throw ConversionError.writerFailed("settings not accepted") }
        writer.add(input)
        if !isWAV { writer.metadata = try await metadata(for: source, tags: tags, cover: cover) }
        guard writer.startWriting() else {
            throw ConversionError.writerFailed(writer.error?.localizedDescription ?? "couldn't start")
        }
        writer.startSession(atSourceTime: .zero)

        // Pump: decode a buffer, hand it to the writer, until the end.
        var position: Int64 = 0
        do {
            while true {
                try Task.checkCancellation()
                while !input.isReadyForMoreMediaData {
                    if writer.status == .failed { throw ConversionError.writerFailed(writer.error?.localizedDescription ?? "failed") }
                    try await Task.sleep(for: .milliseconds(2))
                }
                guard let buffer = try nextBuffer(file, channels: channels, rate: rate, position: position,
                                                  format: formatDescription) else { break }
                position += Int64(CMSampleBufferGetNumSamples(buffer))
                guard input.append(buffer) else {
                    throw ConversionError.writerFailed(writer.error?.localizedDescription ?? "couldn't add audio")
                }
                if totalFrames > 0 { onFraction(min(1, Double(position) / Double(totalFrames))) }
            }
        } catch {
            writer.cancelWriting()
            throw error
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else {
            throw ConversionError.writerFailed(writer.error?.localizedDescription ?? "didn't finish")
        }
    }

    /// The writer's settings for a target.
    private static func outputSettings(_ target: ConversionTarget,
                                       source: AudioStreamBasicDescription) -> [String: Any] {
        let channels = Int(source.mChannelsPerFrame), rate = source.mSampleRate
        switch target.format {
        case .aac:
            return [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: aacSampleRate(rate),
                    AVNumberOfChannelsKey: channels,
                    AVEncoderBitRateKey: (target.bitrate ?? MusicConversion.defaultBitrate) * 1000,
                    AVEncoderBitRateStrategyKey: AVAudioBitRateStrategy_Constant]
        case .alac:
            // A compressed source reports 0 bits: 16 then; 24 for anything deeper.
            let bits = source.mBitsPerChannel > 16 ? 24 : 16
            return [AVFormatIDKey: kAudioFormatAppleLossless, AVSampleRateKey: rate,
                    AVNumberOfChannelsKey: channels, AVEncoderBitDepthHintKey: bits]
        default:
            return [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: rate, AVNumberOfChannelsKey: channels,
                    AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
                    AVLinearPCMIsNonInterleaved: false]
        }
    }

    /// AAC's sample rate: the source's up to 48 kHz, else 44.1 or 48 kHz
    /// from the same family.
    static func aacSampleRate(_ rate: Double) -> Double {
        guard rate > 48_000 else { return rate }
        return Int(rate) % 44_100 == 0 ? 44_100 : 48_000
    }

    /// Decodes the next buffer, or `nil` at the end. The last buffer holds
    /// only its real frames.
    private static func nextBuffer(_ file: ExtAudioFileRef, channels: UInt32, rate: Double, position: Int64,
                                   format: CMAudioFormatDescription) throws -> CMSampleBuffer? {
        let bytesPerFrame = Int(4 * channels)
        let capacity = Int(framesPerBuffer) * bytesPerFrame
        var block: CMBlockBuffer?
        CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: capacity,
                                           blockAllocator: nil, customBlockSource: nil, offsetToData: 0,
                                           dataLength: capacity, flags: kCMBlockBufferAssureMemoryNowFlag,
                                           blockBufferOut: &block)
        guard let block else { throw ConversionError.writerFailed("out of memory") }
        var pointer: UnsafeMutablePointer<CChar>?
        CMBlockBufferGetDataPointer(block, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: nil,
                                    dataPointerOut: &pointer)
        var list = AudioBufferList(mNumberBuffers: 1,
                                   mBuffers: AudioBuffer(mNumberChannels: channels, mDataByteSize: UInt32(capacity),
                                                         mData: pointer))
        var frames = framesPerBuffer
        let status = ExtAudioFileRead(file, &frames, &list)
        guard status == noErr else { throw ConversionError.unreadable(status) }
        guard frames > 0 else { return nil }

        var data = block
        if frames < framesPerBuffer {
            var trimmed: CMBlockBuffer?
            CMBlockBufferCreateWithBufferReference(allocator: nil, referenceBuffer: block, offsetToData: 0,
                                                   dataLength: Int(frames) * bytesPerFrame, flags: 0,
                                                   blockBufferOut: &trimmed)
            guard let trimmed else { throw ConversionError.writerFailed("out of memory") }
            data = trimmed
        }
        var sample: CMSampleBuffer?
        CMAudioSampleBufferCreateReadyWithPacketDescriptions(
            allocator: nil, dataBuffer: data, formatDescription: format, sampleCount: CMItemCount(frames),
            presentationTimeStamp: CMTime(value: position, timescale: CMTimeScale(rate)),
            packetDescriptions: nil, sampleBufferOut: &sample)
        guard let sample else { throw ConversionError.writerFailed("couldn't make a sample buffer") }
        return sample
    }

    /// The tags for a converted MPEG-4 file.
    private static func metadata(for source: URL, tags: ConversionTags, cover: Data?) async throws -> [AVMetadataItem] {
        let items = (try? await AVURLAsset(url: source).load(.metadata)) ?? []
        let isMPEG4 = AudioFormat.candidates(forExtension: source.pathExtension).contains(.alac)
        let hasOwnArtwork = !AVMetadataItem.metadataItems(from: items, filteredByIdentifier: .commonIdentifierArtwork)
            .isEmpty
        // An added cover (#111), only when the file has none of its own.
        var added: AVMetadataItem?
        if let cover, !hasOwnArtwork {
            let item = AVMutableMetadataItem()
            item.identifier = .iTunesMetadataCoverArt
            item.value = cover as NSData
            let isPNG = cover.starts(with: [0x89, 0x50, 0x4E, 0x47])
            item.dataType = (isPNG ? kCMMetadataBaseDataType_PNG : kCMMetadataBaseDataType_JPEG) as String
            added = item
        }
        if isMPEG4 {
            return items.filter { $0.identifier?.rawValue != "itlk/com.apple.iTunes.iTunSMPB" } + [added].compactMap { $0 }
        }
        var out: [AVMetadataItem] = []
        func add(_ id: AVMetadataIdentifier, _ value: (NSCopying & NSObjectProtocol)?, dataType: String? = nil) {
            guard let value else { return }
            let item = AVMutableMetadataItem()
            item.identifier = id
            item.value = value
            if let dataType { item.dataType = dataType }
            out.append(item)
        }
        add(.iTunesMetadataSongName, tags.title as NSString)
        add(.iTunesMetadataArtist, tags.artist as NSString?)
        add(.iTunesMetadataAlbumArtist, tags.albumArtist as NSString?)
        add(.iTunesMetadataAlbum, tags.album as NSString?)
        add(.iTunesMetadataUserGenre, tags.genre as NSString?)
        add(.iTunesMetadataComposer, tags.composer as NSString?)
        add(.iTunesMetadataReleaseDate, tags.year.map { String($0) as NSString })
        if tags.trackNumber > 0 {
            add(.iTunesMetadataTrackNumber, numberPair(tags.trackNumber, of: 0) as NSData,
                dataType: kCMMetadataBaseDataType_RawData as String)
        }
        if tags.discNumber > 0 {
            add(.iTunesMetadataDiscNumber, numberPair(tags.discNumber, of: tags.discCount) as NSData,
                dataType: kCMMetadataBaseDataType_RawData as String)
        }
        if tags.isCompilation {
            add(.iTunesMetadataDiscCompilation, Data([1]) as NSData, dataType: kCMMetadataBaseDataType_RawData as String)
        }
        // The file's own artwork (ID3, AIFF), whatever key space it's in.
        if let art = AVMetadataItem.metadataItems(from: items, filteredByIdentifier: .commonIdentifierArtwork).first,
           let data = try? await art.load(.dataValue) {
            let isPNG = data.starts(with: [0x89, 0x50, 0x4E, 0x47])
            add(.iTunesMetadataCoverArt, data as NSData,
                dataType: (isPNG ? kCMMetadataBaseDataType_PNG : kCMMetadataBaseDataType_JPEG) as String)
        }
        if let added { out.append(added) }
        return out
    }

    /// iTunes' `trkn`/`disk` value: number and total, big-endian, padded.
    private static func numberPair(_ number: Int, of total: Int) -> Data {
        let n = UInt16(clamping: number), t = UInt16(clamping: total)
        return Data([0, 0, UInt8(n >> 8), UInt8(n & 0xFF), UInt8(t >> 8), UInt8(t & 0xFF), 0, 0])
    }
}
