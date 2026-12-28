//
//  PhotoImage.swift
//  QueueSync › Core › SyncEngine
//
//  PURPOSE
//  Turns a photo from the Photos library into the JPEG QueueSync writes to
//  the player's photos folder (issue #68): a screen-size copy that fits
//  inside the player's `PhotoFeature.outputSize` (usually twice its photo
//  viewer), so it stays sharp and opens quickly. Smaller photos keep their
//  size. There's no full-size option (#129): players show a photo fitted
//  to their screen, and some skip big files. The player's own numbers,
//  are in its entry in BuiltInPlayers.json; why, in its docs/research notes.
//  HEIC and PNG become JPEG too. Always a BASELINE JPEG in RGB (what small
//  players' decoders handle), quality 0.85, turned the right way up, with
//  NO metadata kept (no location, camera details or orientation tag).
//
//  Works entirely in memory with ImageIO and Core Graphics; reads nothing
//  from disk and writes nothing. The App's `PhotoRendering` supplies the
//  image (encoded bytes, or an image PhotoKit already drew).
//

import CoreGraphics
import Foundation
import ImageIO

/// A photo as the Photos library hands it over.
enum PhotoImageContent {
    /// Encoded image bytes (JPEG, HEIC, PNG…), with any orientation tag.
    case data(Data)
    /// An image already drawn the right way up.
    case image(CGImage)
}

/// Reads photos from the Photos library for writing to the card.
///
/// `SyncExecutor` calls it once per photo, on its background thread.
protocol PhotoRendering: Sendable {
    /// The photo, or `nil` if it can't be read (deleted since planning,
    /// not downloaded from iCloud…).
    ///
    /// - Parameters:
    ///   - assetID: `PhotoAsset.id`.
    ///   - box: The output size (`PhotoFeature.outputSize`). Anything at
    ///     least this big will do.
    func content(for assetID: String, fitting box: PixelSize) -> PhotoImageContent?

    /// `true` only if the library can be read and no longer has the photo
    /// (#403), so it isn't one that just can't be read now.
    func isDeleted(_ assetID: String) -> Bool
}

extension PhotoRendering {
    /// Can't tell.
    func isDeleted(_ assetID: String) -> Bool { false }
}

/// Making photo files.
enum PhotoImage {

    /// File types QueueSync may write or remove in the photos folder,
    /// lowercased. It writes only `.jpg`; the others are older copies.
    static let cardFileExtensions: Set<String> = ["jpg", "jpeg", "png"]

    /// JPEG quality (0…1).
    static let quality = 0.85

    /// The size a `width` × `height` photo is written at: unchanged if it
    /// already fits, else scaled down to fit `box`, keeping its shape.
    static func outputSize(width: Int, height: Int, fitting box: PixelSize) -> (width: Int, height: Int) {
        guard width > 0, height > 0 else { return (0, 0) }
        let scale = min(1, Double(box.width) / Double(width), Double(box.height) / Double(height))
        return (max(1, Int((Double(width) * scale).rounded())), max(1, Int((Double(height) * scale).rounded())))
    }

    /// Makes the card file for a photo.
    ///
    /// - Returns: Baseline RGB JPEG data, or `nil` if the image can't be read.
    static func makeJPEG(from content: PhotoImageContent, fitting box: PixelSize) -> Data? {
        switch content {
        case .data(let data): makeJPEG(from: data, fitting: box)
        case .image(let image): makeJPEG(from: image, fitting: box)
        }
    }

    /// From encoded bytes: decoded straight at the output size (cheap for
    /// big camera photos), with its orientation tag applied.
    static func makeJPEG(from data: Data, fitting box: PixelSize) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? Int,
              let height = props[kCGImagePropertyPixelHeight] as? Int else { return nil }
        // EXIF orientations 5–8 are turned a quarter: width and height swap.
        let orientation = props[kCGImagePropertyOrientation] as? Int ?? 1
        let (upright, uprightHeight) = (5...8).contains(orientation) ? (height, width) : (width, height)
        let size = outputSize(width: upright, height: uprightHeight, fitting: box)
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(size.width, size.height),
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return CoverImage.baselineJPEG(from: image, width: image.width, height: image.height, quality: quality)
    }

    /// From an image PhotoKit already drew the right way up.
    static func makeJPEG(from image: CGImage, fitting box: PixelSize) -> Data? {
        let size = outputSize(width: image.width, height: image.height, fitting: box)
        return CoverImage.baselineJPEG(from: image, width: size.width, height: size.height, quality: quality)
    }
}
