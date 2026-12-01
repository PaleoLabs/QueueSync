// Copies an .m4a/.m4b without re-encoding and adds title, artist and album tags.
// Usage: swift Scripts/tag-audio.swift <in> <out> <title> <artist> <album>
// (Used by make-r1-check-kit.sh.)
import AVFoundation

let a = CommandLine.arguments
guard a.count == 6 else { print("usage: tag-audio.swift in out title artist album"); exit(2) }

func item(_ id: AVMetadataIdentifier, _ value: String) -> AVMetadataItem {
    let m = AVMutableMetadataItem()
    m.identifier = id
    m.value = value as NSString
    m.extendedLanguageTag = "und"
    return m
}

let asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
guard let s = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetPassthrough) else {
    print("tag: can't export \(a[1])"); exit(1)
}
s.outputURL = URL(fileURLWithPath: a[2])
s.outputFileType = .m4a
s.metadata = [
    item(.iTunesMetadataSongName, a[3]),
    item(.iTunesMetadataArtist, a[4]),
    item(.iTunesMetadataAlbumArtist, a[4]),
    item(.iTunesMetadataAlbum, a[5]),
]
let done = DispatchSemaphore(value: 0)
s.exportAsynchronously { done.signal() }
done.wait()
if s.status != .completed { print("tag failed for \(a[1]): \(s.error.map { "\($0)" } ?? "?")"); exit(1) }
